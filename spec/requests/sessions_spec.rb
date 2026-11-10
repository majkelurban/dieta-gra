require "rails_helper"

RSpec.describe "Sessions" do
  let!(:user) { User.create!(email_address: "a@example.com", password: "secret123") }

  it "logs in with valid credentials" do
    post session_path, params: { email_address: "a@example.com", password: "secret123" }
    expect(response).to redirect_to(root_path)
    expect(user.sessions.count).to eq(1)
  end

  it "rejects invalid credentials" do
    post session_path, params: { email_address: "a@example.com", password: "wrong" }
    expect(response).to redirect_to(new_session_path)
    expect(user.sessions.count).to eq(0)
  end

  it "logs out" do
    post session_path, params: { email_address: "a@example.com", password: "secret123" }
    delete session_path
    expect(response).to redirect_to(new_session_path)
    expect(user.sessions.count).to eq(0)
  end
end
