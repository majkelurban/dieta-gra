require "rails_helper"

RSpec.describe "Badges" do
  let(:user) { create_user }

  before { sign_in(user) }

  it "shows the cabinet with locked badges and a hidden one without its name" do
    get game_path
    expect(response.body).to include("data-game-badges").and include("0 z 18").and include("Pierwszy kęs")
    expect(response.body).to include("Ukryta odznaka")
    expect(response.body).not_to include("Nocny marek")
    expect(response.body).to include('data-badge="first_meal"').and include('data-earned="false"')
  end

  it "does not leak the slug of a locked hidden badge into the HTML" do
    get game_path
    expect(response.body).not_to include("night_owl")
    expect(response.body).not_to include("first_cheat")
  end

  it "ignores a stored slug that is not in the catalogue when counting" do
    UserAchievement.insert_all!([ { user_id: user.id, slug: "gone", earned_on: Date.current } ])
    get game_path
    expect(response.body).to include("0 z 18")
  end

  it "shows an earned badge with its name and date, and reveals a hidden one once earned" do
    user.achievements.create!(slug: "first_meal", earned_on: Date.current)
    user.achievements.create!(slug: "night_owl", earned_on: Date.current)
    get game_path
    expect(response.body).to include('data-earned="true"').and include("2 z 18").and include("Nocny marek")
  end

  it "does not show the cabinet when the module is off" do
    patch game_path, params: { enabled: "0" }
    get game_path
    expect(response.body).not_to include("data-game-badges")
  end

  it "toasts a new badge on the page after the action that earned it" do
    FoodLogEntry.insert_all!([ { user_id: user.id, eaten_on: Date.current, meal_type: "snack", kind: "product", name: "Apple", grams: 100, kcal: 50, protein: 0, fat: 0, carbs: 10 } ])
    post steps_path, params: { steps: "1000" }
    expect(user.achievements.pluck(:slug)).to include("first_meal")
    follow_redirect!
    expect(response.body).to include("data-badge-toast").and include("Nowa odznaka").and include("Pierwszy kęs")
    get root_path
    expect(response.body).not_to include("data-badge-toast")
  end
end
