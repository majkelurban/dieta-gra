module Workouts
  # Rotation: the template after the one used in the last finished workout (cyclic, by creation), else the first.
  class NextTemplate
    def self.call(user:)
      list = user.workout_templates.joins(:items).distinct.order(:created_at).to_a
      return nil if list.empty?

      last = user.workouts.finished.where.not(workout_template_id: nil).order(started_at: :desc).first&.workout_template_id
      i = list.index { _1.id == last }
      i ? list[(i + 1) % list.size] : list.first
    end
  end
end
