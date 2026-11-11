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
  # Result: `entries` (created), `empty_slots` ([date, meal_type] for which no recipe was found),
  # `allocation` (the Pantry::Allocate result for the range, nil when nothing was created) and
  # `error` (:user_required, :invalid_date, :invalid_range, :invalid_slots, :invalid_target,
  # :invalid_tags, :invalid_ratios) with `success?`.
  class Generate
    MAX_DAYS = 14
    DEFAULT_SLOTS = %w[breakfast lunch dinner].freeze

    Result = Data.define(:entries, :empty_slots, :allocation, :error) do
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

      generate(from, to)
    end

    private

    def generate(from, to)
      @to_date = to
      @pool = load_pool
      @pantry = PantryItem.where(user_id: @user.id).where.not(quantity: 0).includes(:product).index_by(&:product_id)
      @used = Hash.new { |h, k| h[k] = Set.new }
      @counts = Hash.new(0)
      @total = 0
      taken = MealPlanEntry.where(user_id: @user.id, planned_on: from..to).pluck(:planned_on, :meal_type).to_set

      entries = []
      empty = []
      (from..to).each do |day|
        @slots.each do |slot|
          next if taken.include?([ day, slot ])

          recipe = pick(day, slot)
          next empty << [ day, slot ] if recipe.nil?

          res = AddEntry.call(user: @user, recipe:, planned_on: day, meal_type: slot, source: "auto", target_kcal: @target_kcal)
          next empty << [ day, slot ] unless res.success?

          entries << res.entry
          remember(recipe, slot)
        end
      end

      allocation = entries.empty? ? nil : Pantry::Allocate.call(user: @user, from:, to:)
      Result.new(entries:, empty_slots: empty, allocation:, error: nil)
    end

    def load_pool
      scope = Recipe.visible_to(@user).where(id: RecipeIngredient.select(:recipe_id)).includes(:tags, ingredients: :product)
      scope = scope.where(meal_type: @slots)
      scope.to_a.map { |r| [ r, r.tags.map { |t| t.tag.downcase }.to_set ] }
           .select { |_, tags| @require_tags.all? { |t| tags.include?(t.downcase) } && @exclude_tags.none? { |t| tags.include?(t.downcase) } }
           .group_by { |r, _| r.meal_type }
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

      wanted = wanted_tags
      preferred = candidates.select { |_, tags| wanted.any? { |t| tags.include?(t) } }
      candidates = preferred if preferred.any?
      candidates.max_by { |recipe, _| [ pantry_score(recipe, day), @random.rand ] }&.first
    end

    # Tags whose share is still below the aimed one.
    def wanted_tags
      @ratios.filter_map { |tag, ratio| tag.downcase if @counts[tag.downcase].to_f / [ @total, 1 ].max < ratio }
    end

    def remember(recipe, slot)
      @used[slot] << recipe.id
      @total += 1
      tags = @pool[slot].find { |r, _| r.id == recipe.id }[1]
      @ratios.each_key { |tag| @counts[tag.downcase] += 1 if tags.include?(tag.downcase) }
    end

    def pantry_score(recipe, day)
      ingredients = recipe.ingredients
      covered = ingredients.count do |ing|
        item = @pantry[ing.product_id]
        item && (item.expires_on.nil? || item.expires_on >= day)
      end
      expiring = ingredients.count do |ing|
        item = @pantry[ing.product_id]
        item&.expires_on && item.expires_on >= day && item.expires_on <= @to_date
      end
      covered.to_f / ingredients.size + expiring * 0.01
    end

    def valid_slots?
      @slots.is_a?(Array) && @slots.any? && @slots.uniq.size == @slots.size && @slots.all? { |s| Recipe::MEAL_TYPES.include?(s) }
    end

    def valid_target?
      t = @target_kcal
      (t.is_a?(Integer) || t.is_a?(Float) || t.is_a?(BigDecimal)) && t.finite? && t >= 1 && t <= 100_000
    end

    def valid_tags?(tags) = tags.is_a?(Array) && tags.all? { |t| t.is_a?(String) && !t.strip.empty? }

    def valid_ratios?
      @ratios.is_a?(Hash) && @ratios.all? { |k, v| k.is_a?(String) && !k.strip.empty? && v.is_a?(Numeric) && v.to_f.between?(0, 1) }
    end

    def failure(error) = Result.new(entries: [], empty_slots: [], allocation: nil, error:)
  end
end
