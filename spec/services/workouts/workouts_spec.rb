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
    a.workout.update_columns(started_at: 9.hours.ago, updated_at: 8.hours.ago)
    a.update_columns(completed_at: 8.hours.ago, updated_at: 8.hours.ago)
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
  let(:bench) { Exercise.global.find_by!(slug: "bench_press") }

  before { sign_in(user) }

  def doc = Nokogiri::HTML(response.body)

  it "starts from the Activity tab, picks exercises on the same screen, keeps typed values when ticking, and finishes" do
    squat
    get exercises_path
    expect(doc.at_css("[data-start-workout]")).to be_present
    post workouts_path
    w = user.workouts.open.first
    expect(response).to redirect_to(workout_path(w))
    get workout_path(w)
    expect(doc.at_css("[data-pick=squat]")).to be_present
    patch workout_path(w), params: { add: squat.id }
    patch workout_path(w), params: { add: squat.id }
    a, b = w.sets.reload.to_a
    patch workout_path(w), params: { sets: { a.id => { weight: "70", reps: "6" }, b.id => { weight: "72,5", reps: "5" } }, toggle: a.id }
    expect(a.reload.completed).to be(true)
    expect([ b.reload.weight_kg.to_f, b.reps, b.completed ]).to eq([ 72.5, 5, false ])
    patch workout_path(w), params: { sets: { b.id => { weight: "75" } }, toggle: b.id }
    expect(b.reload.weight_kg.to_f).to eq(75.0)
    patch workout_path(w), params: { sets: { b.id => { reps: "4" } }, toggle: b.id }
    expect([ b.reload.completed, b.reps ]).to eq([ false, 4 ])
    patch workout_path(w), params: { sets: { b.id => { reps: "6" } }, autosave: "1" }
    expect(response).to have_http_status(:no_content)
    expect(b.reload.reps).to eq(6)
    patch workout_path(w), params: { finish: "1" }
    expect(w.reload).not_to be_open
    expect(w.sets.count).to eq(1)
    get exercise_path(squat)
    expect(doc.at_css("[data-session]")).to be_present
  end

  it "adds a set from an exercise page" do
    post workout_sets_path(exercise_id: squat.id)
    expect(user.workouts.open.first.sets.count).to eq(1)
  end

  it "does not let one user change another's workout or sets" do
    other = create_user(email_address: "b@example.com")
    ow = other.workouts.create!(performed_on: Date.current, started_at: Time.current)
    set = ow.sets.create!(exercise: squat, position: 1, set_number: 1)
    patch workout_path(ow), params: { toggle: set.id }
    expect(response).to have_http_status(:not_found)
    mine = Workouts::Start.call(user:)
    patch workout_path(mine), params: { sets: { set.id => { weight: "999" } } }
    expect(set.reload.weight_kg).to be_nil
    get workout_path(ow)
    expect(response).to have_http_status(:not_found)
  end

  it "survives garbage params" do
    w = Workouts::Start.call(user:)
    patch workout_path(w), params: { sets: "x" }
    patch workout_path(w), params: { sets: { "nope" => "x" }, toggle: "zzz", add: "zzz" }
    expect(response).to have_http_status(:see_other)
  end

  it "shows the catalogue on its own page and the Activity tab without it" do
    squat
    get exercises_path
    expect(doc.css("[data-exercise]")).to be_empty
    get catalog_exercises_path
    expect(doc.at_css("[data-exercise=squat]")).to be_present
    expect(doc.css("ul.divide-y li").first.text).to include(I18n.t("activity.add_custom"))
  end
end
