module MealPlans
  # Read-only: the user's plan entries from days before today that were never marked eaten,
  # oldest first (so a long backlog is worked through from the start), at most MAX entries.
  # `total` is the real count, so the screen can say "and N more". AddEntry's `overdue`
  # list is taken from here, so there is one definition. Nothing is changed here: the user decides per entry (MarkEaten or RemoveEntry).
  #
  # Result: `entries` (with recipes and products loaded), `total`, `error` (:user_required) and `success?`.
  class Overdue
    MAX = 50
    Result = Data.define(:entries, :total, :error) do
      def success? = error.nil?
      def any? = total.positive?
    end

    def self.call(...) = new(...).call

    def initialize(user:)
      @user = user
    end

    def call
      return Result.new(entries: [], total: 0, error: :user_required) if @user.nil?

      scope = @user.meal_plan_entries.uneaten.where(planned_on: ...FoodLog::Entries.today_for(@user))
      Result.new(entries: scope.ordered.includes(:recipe, :product).limit(MAX).to_a, total: scope.count, error: nil)
    end
  end
end
