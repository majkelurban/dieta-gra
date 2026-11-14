require "rails_helper"

RSpec.describe "Exercises tab", type: :request do
  let!(:user) { create_user }

  before { Exercises::SeedGlobal.call }

  it "sends guests to login" do
    get exercises_path
    expect(response).to redirect_to(new_session_path)
  end

  context "signed in" do
    before { sign_in(user) }

    it "lists the catalogue with the Activity tab active" do
      get catalog_exercises_path
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("[data-exercise]").size).to eq(40)
      expect(doc.css("nav a[aria-current=page]").map { _1.text.strip }).to eq([ I18n.t("nav.activity") ])
    end

    it "filters by group and query" do
      get catalog_exercises_path(group: "core", q: "deska")
      slugs = Nokogiri::HTML(response.body).css("[data-exercise]").map { _1["data-exercise"] }
      expect(slugs).to eq(%w[plank side_plank])
    end

    it "adds a private exercise" do
      expect { post exercises_path, params: { exercise: { name: "Cable crossover", muscle_group: "chest", kind: "reps" } } }.to change(Exercise, :count).by(1)
      expect(response).to redirect_to(catalog_exercises_path)
    end

    it "re-renders the form on errors and survives a malformed param" do
      post exercises_path, params: { exercise: { name: "", muscle_group: "chest", kind: "reps" } }
      expect(response).to have_http_status(:unprocessable_content)
      post exercises_path, params: { exercise: "x" }
      expect(response).to have_http_status(:bad_request)
    end
  end
end
