require "rails_helper"

RSpec.describe "Cheat meals" do
  let(:user) { create_user }
  let(:today) { FoodLog::Entries.today_for(user) }

  before { sign_in(user) }

  it "refuses without stock" do
    post cheat_meals_path(date: today.iso8601, meal_type: "dinner")
    expect(response).to redirect_to(root_path(date: today))
    expect(flash[:alert]).to eq(I18n.t("flash.cheat_meals.none"))
    expect(user.food_log_entries).to be_empty
  end

  it "logs one when there is stock" do
    (-14..-1).each { |i| %w[meals steps].each { |id| user.game_events.create!(kind: "quest_daily", key: "quest:daily:#{today + i}:#{id}", xp: 15, occurred_on: today + i) } }
    post cheat_meals_path(date: today.iso8601, meal_type: "dinner")
    expect(flash[:notice]).to eq(I18n.t("flash.cheat_meals.logged"))
    expect(user.food_log_entries.where(kind: "cheat").count).to eq(1)
  end

  it "refuses a past date" do
    (-14..-1).each { |i| %w[meals steps].each { |id| user.game_events.create!(kind: "quest_daily", key: "quest:daily:#{today + i}:#{id}", xp: 15, occurred_on: today + i) } }
    post cheat_meals_path(date: (today - 2).iso8601, meal_type: "dinner")
    expect(flash[:alert]).to eq(I18n.t("flash.cheat_meals.only_today"))
    expect(user.food_log_entries).to be_empty
  end

  it "404s on a bad meal type" do
    post cheat_meals_path(date: today.iso8601, meal_type: "brunch")
    expect(response).to have_http_status(:not_found)
  end
end
