require "rails_helper"

RSpec.describe Workouts::ScreenData do
  let!(:user) { create_user }
  let!(:bench) { Exercise.create!(name: "Bench", kind: "reps", muscle_group: "chest") }
  let!(:squat) { Exercise.create!(name: "Squat", kind: "reps", muscle_group: "legs") }

  def finished(days_ago, sets)
    w = Workout.create!(user:, performed_on: Date.current - days_ago, started_at: days_ago.days.ago, finished_at: days_ago.days.ago + 1.hour)
    sets.each_with_index { |(ex, kg, reps), i| WorkoutSet.create!(workout: w, exercise: ex, position: 1, set_number: i + 1, weight_kg: kg, reps:, completed: true) }
    w
  end

  it "gives last set and hint per exercise with a fixed number of queries" do
    finished(3, [ [ bench, 40, 12 ], [ bench, 40, 12 ] ])
    finished(1, [ [ bench, 50, 12 ], [ bench, 50, 12 ], [ squat, 80, 8 ] ])
    open = Workout.create!(user:, performed_on: Date.current, started_at: Time.current)
    WorkoutSet.create!(workout: open, exercise: bench, position: 1, set_number: 1)
    WorkoutSet.create!(workout: open, exercise: squat, position: 2, set_number: 1)

    one = count_queries { described_class.call(user:, workout: open, exercises: [ bench ]) }
    two = count_queries { described_class.call(user:, workout: open, exercises: [ bench, squat ]) }
    expect(two).to eq(one)

    data = described_class.call(user:, workout: open, exercises: [ bench, squat ])
    expect(data.for(bench).last.weight_kg).to eq(50)
    expect(data.for(bench).hint).to eq(52.5)
    expect(data.for(squat).hint).to be_nil # 8 reps, below TOP_REPS
    expect(data.records).to be_empty
  end

  def count_queries
    n = 0
    cb = ->(*, payload) { n += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) }
    ActiveSupport::Notifications.subscribed(cb, "sql.active_record") { yield }
    n
  end
end
