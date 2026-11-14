require "rails_helper"

RSpec.describe "PWA tabs" do
  let!(:user) { create_user }

  def sign_in
    post session_path, params: { email_address: "a@example.com", password: "secret123" }
  end

  it "sends guests to the login page" do
    [ root_path, exercises_path, recipes_path, profile_path ].each do |path|
      get path
      expect(response).to redirect_to(new_session_path)
    end
  end

  it "shows the bottom bar with the active tab marked" do
    sign_in
    { root_path => I18n.t("nav.plan"), exercises_path => I18n.t("nav.activity"), recipes_path => I18n.t("nav.recipes"), profile_path => I18n.t("nav.profile") }.each do |path, label|
      get path
      expect(response).to have_http_status(:ok)
      doc = Nokogiri::HTML(response.body)
      expect(doc.css("nav a").map { _1.text.strip }).to eq(%w[plan activity recipes profile].map { I18n.t("nav.#{_1}") })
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
    doc = Nokogiri::HTML(response.body)
    expect(response.body).to include(user.email_address)
    expect(doc.css("form[action='#{session_path}'] button").size).to eq(1)
    expect { delete session_path }.to change { user.sessions.count }.from(1).to(0)
    expect(response).to redirect_to(new_session_path)
  end

  it "marks flash messages for screen readers and for Turbo" do
    post session_path, params: { email_address: "a@example.com", password: "wrong" }
    follow_redirect!
    alert = Nokogiri::HTML(response.body).at_css("[role=alert]")
    expect(alert.text).to eq(I18n.t("flash.sessions.invalid_credentials"))
    expect(alert["data-turbo-temporary"]).not_to be_nil
  end

  it "labels the sign in fields" do
    get new_session_path
    doc = Nokogiri::HTML(response.body)
    expect(doc.css("label.sr-only").map { _1.text.strip }).to eq([ I18n.t("forms.email"), I18n.t("forms.password") ])
  end

  it "keeps the Polish and English UI files in step, and every key used in views exists" do
    flatten = lambda do |hash, prefix = nil|
      hash.flat_map { |k, v| v.is_a?(Hash) ? flatten.call(v, [ prefix, k ].compact.join(".")) : [ [ prefix, k ].compact.join(".") ] }
    end
    pl = flatten.call(YAML.load_file(Rails.root.join("config/locales/ui.pl.yml"))["pl"])
    en = flatten.call(YAML.load_file(Rails.root.join("config/locales/ui.en.yml"))["en"])
    expect(pl.sort).to eq(en.sort)

    used = Dir[Rails.root.join("app/{views,controllers}/**/*.{erb,rb}")].flat_map { File.read(_1).scan(/\bt\("(\.?[a-z_]+(?:\.[a-z_]+)+)"\)/).flatten }
    expect((used.uniq - pl)).to be_empty
  end
end
