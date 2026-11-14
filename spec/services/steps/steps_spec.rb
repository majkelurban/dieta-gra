require "rails_helper"

RSpec.describe "Steps", type: :request do
  let!(:user) { create_user }

  it "records, replaces (not adds), takes spaces, rejects junk, future and anonymous" do
    expect(Steps::Record.call(user:, steps: "8 500")).to be_success
    expect(Steps::Record.call(user:, steps: "9000")).to be_success
    expect(user.step_logs.sole).to have_attributes(steps: 9000, source: "manual")
    %w[abc -5 1.5 9999999].each { expect(Steps::Record.call(user:, steps: _1).error).to eq(:invalid) }
    expect(Steps::Record.call(user:, steps: "1", date: Date.current + 1).error).to eq(:bad_date)
    expect(Steps::Record.call(user: nil, steps: "1").error).to eq(:user_required)
    expect(Steps::Record.call(user:, steps: "200001").error).to eq(:invalid)
    expect(user.step_logs.count).to eq(1)
  end

  it "enforces the range in the database" do
    expect { StepLog.new(user:, logged_on: Date.current, steps: -1).save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid)
  end

  describe "ring on the Plan screen" do
    before { sign_in(user) }

    it "shows the ring, saves a count for a past day, and hides it for future days" do
      yesterday = Date.current - 1
      goal = user.user_goal.steps_goal
      post steps_path, params: { steps: "3500", date: yesterday.iso8601 }
      post steps_path, params: { steps: "1000", date: (Date.current - 2).iso8601 }
      post steps_path, params: { steps: "oops" }
      expect(flash[:alert]).to be_present
      get root_path
      expect(Nokogiri::HTML(response.body).css("[data-ring]").map { _1["data-ring"] }).to eq(%w[kcal protein steps])
      get root_path(date: yesterday.iso8601)
      doc = Nokogiri::HTML(response.body)
      expect(doc.at_css("[data-ring=steps]")["data-ring-percent"]).to eq((3500 * 100 / goal).to_s)
      expect(doc.at_css("[data-ring=steps]").text).to include("3 500")
      get root_path(date: (Date.current + 1).iso8601)
      expect(Nokogiri::HTML(response.body).css("[data-steps]")).to be_empty
    end

    it "keeps each user's steps private" do
      other = create_user(email_address: "q@example.com")
      Steps::Record.call(user: other, steps: "77777")
      get root_path
      expect(response.body).not_to include("77 777")
    end
  end
end
