require "rails_helper"

RSpec.describe "Workouts" do
  let(:user) { create_user }
  let(:other) { create_user(email_address: "b@example.com") }
  let(:squat) { Exercises::SeedGlobal.call && Exercise.global.find_by!(slug: "squat") }

  def tick(set, weight, reps)
    Workouts::LogSet.call(user: set.workout.user, set_id: set.id, weight:, reps:, completed: "true")
  end

  it "adds sets to one open workout, numbering them, and prefills from the previous set" do
    a = Workouts::AddSet.call(user:, exercise_id: squat.id)
    tick(a, "80,5", "8")
    b = Workouts::AddSet.call(user:, exercise_id: squat.id)
    expect(b.workout).to eq(a.workout)
    expect([ b.set_number, b.weight_kg.to_f, b.reps ]).to eq([ 2, 80.5, 8 ])
    expect(user.workouts.open.count).to eq(1)
  end

  it "prefills from the same set number of the last finished session" do
    a = Workouts::AddSet.call(user:, exercise_id: squat.id)
    tick(a, "100", "5")
    Workouts::Finish.call(workout: a.workout, at: Time.current + 30.minutes)
    n = Workouts::AddSet.call(user:, exercise_id: squat.id)
    expect([ n.weight_kg.to_f, n.reps ]).to eq([ 100.0, 5 ])
  end

  it "finishes: drops unticked sets, logs a strength activity, and deletes an empty workout" do
    a = Workouts::AddSet.call(user:, exercise_id: squat.id)
    tick(a, "60", "10")
    Workouts::AddSet.call(user:, exercise_id: squat.id)
    expect(Workouts::Finish.call(workout: a.workout, at: Time.current + 45.minutes)).to eq(:finished)
    w = a.workout.reload
    expect(w.sets.count).to eq(1)
    expect(w.volume).to eq(600.0)
    expect(user.activity_logs.find_by(sport: "strength").minutes).to be_between(44, 46)
    empty = Workouts::AddSet.call(user:, exercise_id: squat.id).workout
    expect(Workouts::Finish.call(workout: empty)).to eq(:discarded)
    expect(Workout.exists?(empty.id)).to be(false)
  end

  it "auto-closes a forgotten workout at its last ticked set" do
    a = Workouts::AddSet.call(user:, exercise_id: squat.id)
    tick(a, "60", "10")
    a.workout.update!(started_at: 9.hours.ago)
    a.update!(completed_at: 8.hours.ago)
    expect(Workouts::Current.call(user:)).to be_nil
    w = a.workout.reload
    expect(w.finished_at).to be_within(5.seconds).of(8.hours.ago)
    expect(w.minutes).to be_between(55, 65)
  end

  it "does not touch other users' sets or finished workouts, and rejects bad values" do
    a = Workouts::AddSet.call(user:, exercise_id: squat.id)
    expect(Workouts::LogSet.call(user: other, set_id: a.id, weight: "1")).to be_nil
    expect(Workouts::LogSet.call(user:, set_id: a.id, weight: "5000").errors).to be_present
    expect(Workouts::AddSet.call(user: other, exercise_id: Exercises::Create.call(user:, name: "Mine", muscle_group: "core").exercise.id)).to be_nil
  end

  it "builds history with records and volume, only from finished workouts" do
    2.times do |i|
      s = Workouts::AddSet.call(user:, exercise_id: squat.id)
      tick(s, (100 + i * 5).to_s, "5")
      s.workout.update!(performed_on: Date.current - (2 - i))
      Workouts::Finish.call(workout: s.workout, at: Time.current + 20.minutes)
    end
    open = Workouts::AddSet.call(user:, exercise_id: squat.id)
    tick(open, "200", "1")
    h = Workouts::ExerciseHistory.call(user:, exercise: squat)
    expect(h.sessions.map(&:volume)).to eq([ 525.0, 500.0 ])
    expect(h.max_weight).to eq(105.0)
    expect(h.best_1rm).to eq(122.5)
  end
end

RSpec.describe "Workout screens", type: :request do
  let!(:user) { create_user }
  let(:squat) { Exercises::SeedGlobal.call && Exercise.global.find_by!(slug: "squat") }

  before { sign_in(user) }

  it "starts from an exercise page, ticks a set, shows it, and finishes" do
    post workout_sets_path(exercise_id: squat.id)
    w = user.workouts.open.first
    expect(response).to redirect_to(workout_path(w))
    patch workout_set_path(w.sets.first), params: { weight: "70", reps: "6", completed: "true" }
    get workout_path(w)
    expect(Nokogiri::HTML(response.body).at_css("[data-workout-set='1'] input[name=weight]")["value"]).to eq("70")
    get exercises_path
    expect(Nokogiri::HTML(response.body).at_css("[data-open-workout]")).to be_present
    post finish_workout_path(w)
    expect(w.reload).not_to be_open
    get exercise_path(squat)
    expect(Nokogiri::HTML(response.body).at_css("[data-session]")).to be_present
  end

  it "404s for someone else's workout and hides other users' private exercises" do
    other = create_user(email_address: "b@example.com")
    w = other.workouts.create!(performed_on: Date.current, started_at: Time.current)
    get workout_path(w)
    expect(response).to have_http_status(:not_found)
    secret = Exercises::Create.call(user: other, name: "Secret", muscle_group: "core").exercise
    get exercise_path(secret)
    expect(response).to have_http_status(:not_found)
  end
end
