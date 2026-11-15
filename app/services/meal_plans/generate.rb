module MealPlans
  # "Plan for me": fills the EMPTY slots of a date range with recipes visible to `user`, as plan
  # entries with source "auto" (through MealPlans::AddEntry), then reserves pantry stock for them
  # (Pantry::Allocate) so the result also tells what is missing.
  #
  # Input
  # - `from`, `to`: Date or ISO 8601 string, at most 14 days (inclusive), any day.
  # - `slots`: meal types to fill each day (default breakfast, lunch, dinner).
  # - `target_kcal`: optional, stored on every created entry (energy of one portion).
  # - `require_tags`: a recipe must have ALL of these tags; `exclude_tags`: none of these.
  # - `ratios`: { "vegetarian" => 0.5 } aims for about that share of the meals to carry the tag
  #   (a preference: when no recipe with the tag is left, other recipes are used).
  # - `random`: a Random, for repeatable results (default Random.new).
  #
  # Rules
  # - A slot (day + meal type) that already has an entry is left alone, eaten or not.
  # - Only recipes with at least one ingredient are used; a recipe is not repeated within the range
  #   until the pool for that meal type is used up (then a new round starts).
  # - Preference order: recipes the pantry covers best (share of ingredients in stock and not
  #   expired on that day), with a bonus for stock that expires inside the range; ties are random.
  #
  # Everything runs in one transaction under a per-user advisory lock, so two calls at once (double
  # click, two tabs) cannot fill the same slot twice, and a failure leaves no half-made plan.
  # Tags are matched ignoring case and surrounding spaces (at most 20, each up to 50 characters).
  #
  # Pantry: afterwards Pantry::Allocate recalculates the WHOLE range, so reservations of entries that
  # were already there are rebuilt chronologically too; a new meal on an earlier day can take stock
  # a later manual meal had. If the allocation fails, nothing is saved (error :allocation_failed).
  #
  # Result: `entries` (created), `empty_slots` ([date, meal_type] for which no recipe was found),
  # `failed_slots` ([date, meal_type, messages] where adding the entry failed), `overdue` (earlier
  # unmarked entries the user should decide about, as in AddEntry), `allocation` (the
  # Pantry::Allocate result, nil when nothing was created) and `error` (:user_required,
  # :invalid_date, :invalid_range, :invalid_slots, :invalid_target, :invalid_tags, :invalid_ratios,
  # :allocation_failed) with `success?`.
  class Generate
    MAX_DAYS = 14
    DEFAULT_SLOTS = %w[breakfast lunch dinner].freeze

    MAX_TAGS = 20
    MAX_TAG_LENGTH = 50

    Result = Data.define(:entries, :empty_slots, :failed_slots, :overdue, :allocation, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, from:, to:, slots: DEFAULT_SLOTS, target_kcal: nil, require_tags: [], exclude_tags: [],
                   ratios: {}, random: Random.new)
      @user = user
      @from = from
      @to = to
      @slots = slots
      @target_kcal = target_kcal
      @require_tags = require_tags
      @exclude_tags = exclude_tags
      @ratios = ratios
      @random = random
    end

    def call
      return failure(:user_required) if @user.nil?

      from = FoodLog::Entries.parse_date(@from)
      to = FoodLog::Entries.parse_date(@to)
      return failure(:invalid_date) if from.nil? || to.nil?
      return failure(:invalid_range) if to < from || (to - from) >= MAX_DAYS
      return failure(:invalid_slots) unless valid_slots?
      return failure(:invalid_target) unless @target_kcal.nil? || valid_target?
      return failure(:invalid_tags) unless valid_tags?(@require_tags) && valid_tags?(@exclude_tags)
      return failure(:invalid_ratios) unless valid_ratios?

      @require = normalize(@require_tags)
      @exclude = normalize(@exclude_tags)
      @aims = @ratios.to_h { |tag, ratio| [ tag.strip.downcase, ratio.to_f ] }
      return failure(:invalid_ratios) if @aims.size != @ratios.size

      result = nil
      ActiveRecord::Base.transaction(requires_new: true) do
        lock_user
        result = generate(from, to)
        raise ActiveRecord::Rollback if result.error
      end
      result
    end

    private

    def generate(from, to)
      @to_date = to
      @pool = load_pool
      @pantry = PantryItem.where(user_id: @user.id).where.not(quantity: 0).includes(:product).group_by(&:product_id)
      @used = Hash.new { |h, k| h[k] = Set.new }
      @counts = Hash.new(0)
      @total = 0
      # Read inside the lock, so a slot filled a moment ago by another request is seen.
      taken = MealPlanEntry.where(user_id: @user.id, planned_on: from..to, product_id: nil).pluck(:planned_on, :meal_type).to_set

      entries = []
      empty = []
      failed = []
      overdue = nil
      (from..to).each do |day|
        @slots.each do |slot|
          next if taken.include?([ day, slot ])

          recipe = pick(day, slot)
          next empty << [ day, slot ] if recipe.nil?

          res = AddEntry.call(user: @user, recipe:, planned_on: day, meal_type: slot, source: "auto", target_kcal: @target_kcal &.to_d)
          remember(recipe, slot)
          next failed << [ day, slot, res.entry.errors.full_messages ] unless res.success?

          entries << res.entry
          overdue = res.overdue if overdue.blank?
        end
      end

      allocation = entries.empty? ? nil : Pantry::Allocate.call(user: @user, from:, to:)
      return failure(:allocation_failed) if allocation && !allocation.success?

      Result.new(entries:, empty_slots: empty, failed_slots: failed, overdue: overdue || [], allocation:, error: nil)
    end

    def lock_user = Support.lock_user(@user)

    def normalize(tags) = tags.map { |t| t.strip.downcase }.uniq

    def load_pool
      scope = Recipe.visible_to(@user).where(id: RecipeIngredient.select(:recipe_id)).includes(:tags, :ingredients)
      scope = scope.where(meal_type: @slots).or(scope.where("recipes.meal_types && ARRAY[?]::varchar[]", @slots))
      pool = Hash.new { |h, k| h[k] = [] }
      scope.to_a.map { |r| [ r, r.tags.map { |t| t.tag.downcase }.to_set ] }
           .select { |_, tags| @require.all? { |t| tags.include?(t) } && @exclude.none? { |t| tags.include?(t) } }
           .each { |r, tags| (r.all_meal_types & @slots).each { |slot| pool[slot] << [ r, tags ] } }
      pool.default_proc = nil
      pool
    end

    def pick(day, slot)
      all = @pool.fetch(slot, [])
      return nil if all.empty?

      candidates = all.reject { |r, _| @used[slot].include?(r.id) }
      if candidates.empty?
        # The pool is used up: start a new round (still no repeats inside the round).
        @used[slot].clear
        candidates = all
      end

      wanted, avoided = steer
      preferred = candidates.select { |_, tags| wanted.any? { |t| tags.include?(t) } }
      if preferred.any?
        candidates = preferred
      else
        fitting = candidates.reject { |_, tags| avoided.any? { |t| tags.include?(t) } }
        candidates = fitting if fitting.any?
      end
      candidates.max_by { |recipe, _| pantry_score(recipe, day) + [ @random.rand ] }&.first
    end

    # Tags below their aimed share are wanted; tags at or above it are avoided (a ratio of 1 never
    # avoids, a ratio of 0 always does). Both are preferences: with no fitting recipe left, any is used.
    def steer
      share = ->(tag) { @total.zero? ? 0.0 : @counts[tag].to_f / @total }
      [ @aims.select { |tag, ratio| ratio == 1 || share.(tag) < ratio }.keys,
        @aims.select { |tag, ratio| ratio < 1 && share.(tag) >= ratio }.keys ]
    end

    def remember(recipe, slot)
      @used[slot] << recipe.id
      @total += 1
      tags = @pool[slot].find { |r, _| r.id == recipe.id }[1] # small pool per slot; fine
      @aims.each_key { |tag| @counts[tag] += 1 if tags.include?(tag) }
    end

    def pantry_score(recipe, day)
      covered = expiring = 0
      recipe.ingredients.each do |ing|
        usable = (@pantry[ing.product_id] || []).select { _1.expires_on.nil? || _1.expires_on >= day }
        next if usable.empty?

        covered += 1
        expiring += 1 if usable.any? { _1.expires_on && _1.expires_on <= @to_date }
      end
      # Lexicographic: coverage first (recipes always have ingredients), then expiring stock.
      [ (covered.to_f / recipe.ingredients.size).round(4), expiring ]
    end

    def valid_slots?
      @slots.is_a?(Array) && @slots.any? && @slots.uniq.size == @slots.size && @slots.all? { |s| Recipe::MEAL_TYPES.include?(s) }
    end

    def valid_target? = Support.valid_target?(@target_kcal)

    def valid_tags?(tags)
      tags.is_a?(Array) && tags.size <= MAX_TAGS &&
        tags.all? { |t| t.is_a?(String) && !t.strip.empty? && t.strip.length <= MAX_TAG_LENGTH }
    end

    def valid_ratios?
      @ratios.is_a?(Hash) && @ratios.size <= MAX_TAGS &&
        @ratios.all? { |k, v| k.is_a?(String) && !k.strip.empty? && k.strip.length <= MAX_TAG_LENGTH && v.is_a?(Numeric) && v.to_f.between?(0, 1) }
    end

    def failure(error) = Result.new(entries: [], empty_slots: [], failed_slots: [], overdue: [], allocation: nil, error:)
  end
end
