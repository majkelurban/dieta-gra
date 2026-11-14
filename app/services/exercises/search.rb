module Exercises
  # Exercises a user can use (global + own) by name (case-insensitive substring, LIKE wildcards escaped),
  # optionally one muscle group, ordered by displayed (translated) name. Read-only; at most LIMIT results.
  class Search
    LIMIT = 100

    def self.call(...) = new(...).call

    def initialize(user:, query: nil, muscle_group: nil)
      @user = user
      @query = query.to_s.squish.first(100)
      @group = muscle_group.to_s
    end

    def call
      return [] if @user.nil?

      scope = Exercise.visible_to(@user)
      scope = scope.where(muscle_group: @group) if Exercise::MUSCLE_GROUPS.include?(@group)
      scope.to_a.select { matches?(_1) }.sort_by { _1.display_name.downcase }.first(LIMIT)
    end

    private

    # Matches the shown name and the English one, so both "przysiad" and "squat" find it.
    def matches?(exercise)
      return true if @query.empty?

      [ exercise.display_name, exercise.name ].any? { _1.downcase.include?(@query.downcase) }
    end
  end
end
