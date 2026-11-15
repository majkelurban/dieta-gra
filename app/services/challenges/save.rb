module Challenges
  # Creates/updates a challenge from flat form values (metric, comparator, threshold, days_required are folded into
  # `rules`). Creators/admins only; edits by the author or admin. Rules and dates are frozen once someone has joined.
  # Errors: :not_allowed, :invalid, :locked.
  class Save
    Result = Data.define(:challenge, :error) do
      def success? = error.nil?
    end

    def self.call(...) = new(...).call

    def initialize(user:, challenge: nil, name: nil, description: nil, starts_on: nil, ends_on: nil, metric: nil, comparator: nil, threshold: nil, days_required: nil)
      @user = user
      @challenge = challenge
      @attrs = { name:, description:, starts_on:, ends_on: }
      @rules = { "metric" => metric.to_s, "comparator" => comparator.to_s, "threshold" => number(threshold), "days_required" => integer(days_required) }
    end

    def call
      return Result.new(@challenge, :not_allowed) unless @user&.can_edit_catalog?

      @challenge ||= Challenge.new(author: @user)
      return Result.new(@challenge, :not_allowed) unless @challenge.new_record? || @user.admin? || @challenge.author_id == @user.id
      return Result.new(@challenge, :locked) if @challenge.persisted? && @challenge.participations.exists? && changes_rules?

      @challenge.assign_attributes(@attrs)
      @challenge.rules = @rules
      @challenge.save ? Result.new(@challenge, nil) : Result.new(@challenge, :invalid)
    rescue ActiveRecord::RecordNotUnique
      @challenge.errors.add(:name, :taken)
      Result.new(@challenge, :invalid)
    end

    private

    def changes_rules?
      @challenge.rules != @rules || @challenge.starts_on.to_s != @attrs[:starts_on].to_s || @challenge.ends_on.to_s != @attrs[:ends_on].to_s
    end

    def number(v)
      Float(v.to_s.tr(",", "."), exception: false)
    end

    def integer(v)
      Integer(v.to_s, exception: false)
    end
  end

  class SetVisibility
    Result = Data.define(:challenge, :error) do
      def success? = error.nil?
    end

    def self.call(user:, challenge:, public:)
      return Result.new(challenge, :not_allowed) unless user&.can_publish_recipes? && (user.admin? || challenge.author_id == user.id)

      challenge.update!(visibility: public ? "public" : "private")
      Result.new(challenge, nil)
    end
  end
end
