require "rails_helper"

RSpec.describe "Profile links", type: :request do
  it "shows creator plans and challenges to everybody, Studio only to creators" do
    sign_in(create_user(email_address: "u@example.com"))
    get profile_path
    html = Nokogiri::HTML(response.body)
    expect(html.at_css("[data-creator-plans-link]")).to be_present
    expect(html.at_css("[data-challenges-link]")).to be_present
    expect(html.at_css("[data-studio-link]")).to be_nil
    delete session_path
    sign_in(create_user(email_address: "c@example.com", role: "creator"))
    get profile_path
    expect(Nokogiri::HTML(response.body).at_css("[data-studio-link]")).to be_present
  end
end
