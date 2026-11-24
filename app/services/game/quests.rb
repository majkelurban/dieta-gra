module Game
  # The quests of a day and of the week, computed from the user's data (nothing is stored but the XP event of a finished
  # quest, key "quest:<scope>:<period>:<id>"). Only things doable every day are daily quests; training is weekly, with the
  # target taken from the user's training days, so it never wrecks someone's own schedule. The goal mode picks the mix.
  module Quests
    Quest = Data.define(:id, :scope, :progress, :target, :period, :label) do
      def done? = progress >= target
      def kind = scope == :daily ? :quest_daily : :quest_weekly
      def key = "quest:#{scope}:#{period}:#{id}"
      def percent = target.zero? ? 100 : [ progress * 100 / target, 100 ].min
    end

    MEAL_ENTRIES = 3

    module_function

    def for(user, date)
      daily(user, date) + weekly(user, date)
    end

    def daily(user, date)
      goal = user.user_goal
      list = [ Quest.new(:meals, :daily, user.food_log_entries.where(eaten_on: date).count, MEAL_ENTRIES, date, :meals) ]
      steps_goal = goal&.steps_goal.to_i
      if steps_goal.positive?
        full = %w[lose lose_fast].include?(goal.goal_mode)
        target = full ? steps_goal : (steps_goal / 2.0).ceil
        list << Quest.new(:steps, :daily, user.step_logs.where(logged_on: date).sum(:steps), target, date, full ? :steps_full : :steps_half)
      end
      supplements = user.supplements.active.count
      if supplements.positive?
        taken = user.supplement_logs.where(taken_on: date, supplement_id: user.supplements.active.select(:id)).distinct.count(:supplement_id)
        list << Quest.new(:supplements, :daily, taken, supplements, date, :supplements)
      end
      if goal&.goal_mode == "gain" && goal.protein_goal_g.to_i.positive?
        list << Quest.new(:protein, :daily, user.food_log_entries.where(eaten_on: date).sum(:protein).round, goal.protein_goal_g, date, :protein)
      end
      list
    end

    def weekly(user, date)
      from = date.beginning_of_week
      range = from..from + 6
      week = from.iso8601
      list = [ Quest.new(:measure, :weekly, user.body_measurements.where(measured_on: range).count.clamp(0, 1), 1, week, :measure) ]
      days = user.user_goal&.training_days.to_a.size
      if days.positive?
        done = user.workouts.where(performed_on: range).where.not(finished_at: nil).distinct.count(:performed_on)
        list << Quest.new(:workouts, :weekly, done, days, week, :workouts)
      end
      list
    end
  end
end
