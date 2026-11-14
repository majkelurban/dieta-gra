require "rails_helper"

RSpec.describe "Today screen", type: :request do
  let!(:user) { create_user }

  it "needs a signed-in user" do
    get root_path
    expect(response).to redirect_to(new_session_path)
    expect(Today::Overview.call(user: nil).error).to eq(:user_required)
  end

  describe "when signed in" do
    before { sign_in(user) }

    it "shows three rings with steps from the log and the weight card" do
      Steps::Record.call(user:, steps: "3500")
      BodyMeasurement.create!(user:, measured_on: Date.current, weight_kg: 88.4)
      get root_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-ring]").map { _1["data-ring"] }).to eq(%w[kcal protein steps])
      expect(doc.at_css("[data-ring=steps]")["data-ring-percent"]).to eq((3500 * 100 / user.user_goal.steps_goal).to_s)
      expect(doc.at_css("[data-today-weight]").text).to include("88.4")
    end

    it "lists the uneaten meals and eating one keeps you on the Today screen" do
      product = create_product(owner: user)
      entry = MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: Date.current, meal_type: "lunch").entry
      get root_path
      expect(Nokogiri::HTML(response.body).css("[data-meal-entry]").size).to eq(1)
      post eat_plan_entry_path(entry, back: "today")
      expect(response).to redirect_to(root_path)
      get root_path
      expect(Nokogiri::HTML(response.body).css("[data-meal-entry]")).to be_empty
    end

    it "saves steps from the Today screen and comes back to it" do
      post steps_path, params: { steps: "1200", back: "today" }
      expect(response).to redirect_to(root_path)
      expect(user.step_logs.sole.steps).to eq(1200)
    end

    it "uses a fixed number of queries however many meals there are" do
      product = create_product(owner: user)
      add = ->(meal) { MealPlans::AddProductEntry.call(user:, product:, grams: 100, planned_on: Date.current, meal_type: meal) }
      count = lambda do
        n = 0
        sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, p| n += 1 unless %w[SCHEMA TRANSACTION].include?(p[:name]) || p[:sql].match?(/\A(BEGIN|COMMIT|SAVEPOINT|RELEASE)/) }
        Today::Overview.call(user:)
        ActiveSupport::Notifications.unsubscribe(sub)
        n
      end
      add.call("lunch")
      count.call
      one = count.call
      3.times { add.call("snack") }
      expect(count.call).to eq(one)
    end
  end
end
