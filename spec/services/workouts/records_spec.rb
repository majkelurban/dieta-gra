require "rails_helper"

RSpec.describe "Workout records and progression" do
  let(:user) { create_user }
  let!(:seed) { Exercises::SeedGlobal.call }
  let(:squat) { Exercise.global.find_by!(slug: "squat") }
  let(:plank) { Exercise.global.find_by!(slug: "plank") }

  def session(exercise, weight, reps, on:, sets: 1)
    w = Workouts::Start.call(user:)
    sets.times do
      s = Workouts::AddSet.call(user:, exercise_id: exercise.id)
      Workouts::LogSet.call(user:, set_id: s.id, weight:, reps:, seconds: (reps if exercise.kind == "time"), completed: "true")
    end
    w.update!(performed_on: on)
    Workouts::Finish.call(workout: w, at: Time.current + 30.minutes)
    w.reload
  end

  it "stores a baseline first, then marks only strictly better results as broken records" do
    session(squat, "100", "5", on: Date.current - 7)
    rec = ExerciseRecord.find_by!(user:, exercise: squat, kind: "max_weight")
    expect([ rec.value.to_f, rec.broken? ]).to eq([ 100.0, false ])
    session(squat, "100", "5", on: Date.current - 3)
    expect(rec.reload.broken?).to be(false)
    session(squat, "105", "3", on: Date.current)
    rec.reload
    expect([ rec.value.to_f, rec.previous_value.to_f, rec.broken? ]).to eq([ 105.0, 100.0, true ])
    expect(ExerciseRecord.find_by!(user:, exercise: squat, kind: "max_volume").value.to_f).to eq(500.0)
  end

  it "records best time for timed exercises" do
    session(plank, nil, "60", on: Date.current)
    expect(ExerciseRecord.find_by!(user:, exercise: plank).kind).to eq("best_time")
  end

  it "suggests +2.5 kg only when every set hit the top reps" do
    session(squat, "80", "12", on: Date.current - 7, sets: 3)
    expect(Workouts::Suggest.call(user:, exercise: squat)).to eq(82.5)
    session(squat, "82.5", "10", on: Date.current - 1, sets: 3)
    expect(Workouts::Suggest.call(user:, exercise: squat)).to be_nil
    expect(Workouts::Suggest.call(user:, exercise: plank)).to be_nil
  end

  it "rotates templates and summarizes weeks" do
    a = user.workout_templates.create!(name: "A", created_at: 2.days.ago)
    b = user.workout_templates.create!(name: "B", created_at: 1.day.ago)
    [ a, b ].each { _1.items.create!(exercise: squat, position: 1) }
    expect(Workouts::NextTemplate.call(user:)).to eq(a)
    w = Workouts::Start.call(user:, template: a)
    Workouts::LogSet.call(user:, set_id: w.sets.first.id, weight: "50", reps: "10", completed: "true")
    Workouts::Finish.call(workout: w, at: Time.current + 20.minutes)
    expect(Workouts::NextTemplate.call(user:)).to eq(b)
    weeks = Workouts::WeekSummary.call(user:, today: Date.current)
    expect(weeks.size).to eq(8)
    expect(weeks.last.volume).to eq(500)
    expect(weeks.last.days).to eq([ Date.current ])
  end
end

RSpec.describe "Workout history and Today card", type: :request do
  let!(:user) { create_user }

  before { sign_in(user) }

  it "shows the workout card on Today, the history page, the timer bar and the new-records block" do
    Exercises::SeedGlobal.call
    squat = Exercise.global.find_by!(slug: "squat")
    get root_path
    expect(Nokogiri::HTML(response.body).at_css("[data-workout-card]")).to be_present
    2.times do |i|
      w = Workouts::Start.call(user:)
      s = Workouts::AddSet.call(user:, exercise_id: squat.id)
      Workouts::LogSet.call(user:, set_id: s.id, weight: (100 + 10 * i).to_s, reps: "5", completed: "true")
      Workouts::Finish.call(workout: w, at: Time.current + 30.minutes)
      @last = w
    end
    get workout_history_index_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("[data-week]").size).to eq(8)
    expect(doc.css("[data-past-workout]").size).to eq(2)
    get workout_path(@last)
    expect(Nokogiri::HTML(response.body).at_css("[data-new-records]")).to be_present
    open = Workouts::Start.call(user:)
    get workout_path(open)
    expect(Nokogiri::HTML(response.body).at_css("[data-rest-bar]")).to be_present
  end
end
