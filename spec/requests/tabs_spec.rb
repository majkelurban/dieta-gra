require "rails_helper"

RSpec.describe "PWA tabs" do
  let!(:user) { create_user }

  def sign_in
    post session_path, params: { email_address: "a@example.com", password: "secret123" }
  end

  it "sends guests to the login page" do
    [ root_path, recipes_path, profile_path ].each do |path|
      get path
      expect(response).to redirect_to(new_session_path)
    end
  end

  it "shows the bottom bar with the active tab marked" do
    sign_in
    { root_path => "Plan", recipes_path => "Przepisy", profile_path => "Profil" }.each do |path, label|
      get path
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("nav a").map { _1.text.strip }).to eq(%w[Plan Przepisy Profil])
      expect(doc.css("nav a[aria-current=page]").map { _1.text.strip }).to eq([ label ])
    end
  end

  it "renders the login page without the bar, in the dark theme" do
    get new_session_path
    expect(response).to have_http_status(:ok)
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("nav")).to be_empty
    expect(doc.at_css("body")["class"]).to include("bg-bg")
    expect(doc.at_css("meta[name=theme-color]")["content"]).to eq("#121110")
  end

  it "signs out from the profile" do
    sign_in
    get profile_path
    expect(response.body).to include(user.email_address)
    delete session_path
    expect(response).to redirect_to(new_session_path)
  end

  it "has Polish and English texts for every key used in the layout" do
    %w[nav.plan nav.recipes nav.profile nav.label app.name plan.empty recipes.empty profile.sign_out].each do |key|
      %i[pl en].each { |loc| expect(I18n.exists?(key, loc)).to be(true), "#{key} missing in #{loc}" }
    end
  end
end
