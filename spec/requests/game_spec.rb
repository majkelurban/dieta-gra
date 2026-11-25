require "rails_helper"

RSpec.describe "Game screen" do
  let(:user) { create_user }

  before { sign_in(user) }

  it "shows level, title and the empty state" do
    get game_path
    expect(response.body).to include("data-game-level").and include("Giermek").and include("Jeszcze nic")
  end

  it "adds one small chip to the Plan screen, and nothing when the module is off" do
    get root_path
    expect(response.body).to include("data-game-chip")
    patch game_path, params: { enabled: "0" }
    get root_path
    expect(response.body).not_to include("data-game-chip")
    get game_path
    expect(response.body).to include("data-game-disabled")
  end

  it "has a back arrow to the profile and an info tooltip on the energy card" do
    get game_path
    expect(response.body).to include("data-back-link")
    get root_path
    expect(response.body).to include("data-energy-info")
  end

  it "shows the streak card" do
    get game_path
    expect(response.body).to include("data-game-streak").and include("0 dni").and include('data-streak-freezes="0"').and include("Zamrożenia")
  end

  it "lists daily and weekly quests and saves the training days" do
    get game_path
    expect(response.body).to include('data-game-quests="daily"').and include('data-game-quests="weekly"')
    expect(response.body).not_to include('data-quest="workouts"')
    patch game_path, params: { training_days_form: "1", training_days: [ "3", "1", "9", "x", "1" ] }
    expect(user.user_goal.reload.training_days).to eq([ 1, 3 ])
    get game_path
    expect(response.body).to include('data-quest="workouts"')
  end

  it "survives a junk training_days param" do
    patch game_path, params: { training_days_form: "1", training_days: { "a" => "b" } }
    expect(response).to have_http_status(:see_other)
  end

  it "saves the sound and vibration switches" do
    Game::Recalculate.call(user:)
    patch game_path, params: { sound: "0", vibration: "1" }
    expect(user.reload.game_profile).to have_attributes(sound: false, vibration: true)
  end

  it "shows the XP toast on the page after the action and only once" do
    user.user_goal.update!(steps_goal: 10_000)
    post steps_path, params: { steps: "10000" }
    follow_redirect!
    expect(response.body).to include("data-xp-toast").and include("+35 XP")
    get root_path
    expect(response.body).not_to include("data-xp-toast")
  end

  it "does not leave a toast behind after a response that is not a redirect" do
    Current.reset
    get game_path
    get root_path
    expect(response.body).not_to include("data-xp-toast")
  end

  it "changes only the switch that was sent" do
    Game::Recalculate.call(user:)
    patch game_path, params: { sound: "0" }
    expect(user.reload.game_profile).to have_attributes(sound: false, vibration: true)
  end

  it "shows no toast when the module is off" do
    patch game_path, params: { enabled: "0" }
    user.user_goal.update!(steps_goal: 10_000)
    post steps_path, params: { steps: "10000" }
    follow_redirect!
    expect(response.body).not_to include("data-xp-toast")
  end
end
