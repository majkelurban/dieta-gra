require "rails_helper"

RSpec.describe "Workout templates" do
  let(:user) { create_user }
  let(:other) { create_user(email_address: "b@example.com") }
  let!(:seed) { Exercises::SeedGlobal.call }
  let(:squat) { Exercise.global.find_by!(slug: "squat") }
  let(:bench) { Exercise.global.find_by!(slug: "bench_press") }
  let(:tpl) { user.workout_templates.create!(name: "Push") }

  def save(**args) = Workouts::SaveTemplate.call(user:, template: tpl, **args)

  it "adds, orders, resizes and removes items, keeping positions 1..n" do
    save(add: squat.id)
    save(add: bench.id)
    a, b = tpl.items.reload.to_a
    save(down: a.id)
    expect(tpl.items.reload.map(&:exercise_id)).to eq([ bench.id, squat.id ])
    save(up: a.id, sets: { a.id => "5" })
    expect(tpl.items.reload.map(&:exercise_id)).to eq([ squat.id, bench.id ])
    expect(a.reload.target_sets).to eq(5)
    save(remove: b.id)
    expect(tpl.items.reload.map(&:position)).to eq([ 1 ])
    save(sets: { a.id => "99" })
    expect(a.reload.target_sets).to eq(5)
  end

  it "rejects other users' templates and exercises" do
    expect(Workouts::SaveTemplate.call(user: other, template: tpl, name: "Hack")).to be(false)
    expect(tpl.reload.name).to eq("Push")
    secret = Exercises::Create.call(user: other, name: "Secret", muscle_group: "core").exercise
    save(add: secret.id)
    expect(tpl.items.count).to eq(0)
    expect(save(name: "")).to be(false)
  end

  it "starts a workout from a template with prefilled sets, and builds a template from a workout" do
    save(add: squat.id)
    tpl.items.first.update!(target_sets: 3)
    w = Workouts::Start.call(user:, template: tpl)
    expect(w.sets.count).to eq(3)
    expect(w.workout_template).to eq(tpl)
    expect(Workouts::Start.call(user:, template: tpl)).to eq(w)
    s = w.sets.first
    Workouts::LogSet.call(user:, set_id: s.id, weight: "50", reps: "5", completed: "true")
    Workouts::Finish.call(workout: w, at: Time.current + 20.minutes)
    t2 = Workouts::TemplateFromWorkout.call(workout: w.reload, name: "Copy")
    expect(t2.items.map { [ _1.exercise_id, _1.target_sets ] }).to eq([ [ squat.id, 1 ] ])
    again = Workouts::Start.call(user:, template: tpl)
    expect(again.sets.first.weight_kg.to_f).to eq(50.0)
  end

  it "does not start with someone else's template" do
    t = other.workout_templates.create!(name: "X")
    t.items.create!(exercise: squat, position: 1)
    w = Workouts::Start.call(user:, template: t)
    expect(w.sets.count).to eq(0)
  end
end

RSpec.describe "Workout templates screens", type: :request do
  let!(:user) { create_user }

  before { sign_in(user) }

  it "creates, edits, starts and deletes" do
    Exercises::SeedGlobal.call
    squat = Exercise.global.find_by!(slug: "squat")
    post workout_templates_path, params: { name: "Legs" }
    tpl = user.workout_templates.first
    expect(response).to redirect_to(edit_workout_template_path(tpl))
    get edit_workout_template_path(tpl)
    expect(Nokogiri::HTML(response.body).at_css("[data-pick=squat]")).to be_present
    patch workout_template_path(tpl), params: { add: squat.id }
    get workout_templates_path
    expect(response.body).to include("Legs")
    post workouts_path(template_id: tpl.id)
    expect(user.workouts.open.first.sets.count).to eq(3)
    delete workout_template_path(tpl)
    expect(WorkoutTemplate.count).to eq(0)
  end

  it "404s on another user's template" do
    other = create_user(email_address: "b@example.com")
    t = other.workout_templates.create!(name: "X")
    get edit_workout_template_path(t)
    expect(response).to have_http_status(:not_found)
    delete workout_template_path(t)
    expect(WorkoutTemplate.count).to eq(1)
  end
end
