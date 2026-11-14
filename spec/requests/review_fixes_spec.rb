require "rails_helper"

RSpec.describe "Review fixes (7e4)", type: :request do
  let(:user) { create_user }

  before { sign_in(user) }

  it "does not crash on malformed measurement params" do
    post measurements_path, params: { m: "x" }
    expect(response).to have_http_status(:see_other)
    patch goals_measurements_path, params: { goal: "x" }
    expect(response).to have_http_status(:see_other)
  end

  it "rejects a garbage date for steps instead of saving to today" do
    expect { post steps_path, params: { steps: "5000", date: "garbage" } }.not_to change(StepLog, :count)
    expect(response).to have_http_status(:see_other)
  end

  it "rejects a birth year in the future" do
    expect(user.user_goal.tap { _1.birth_year = Date.current.year + 1 }).not_to be_valid
  end
end
