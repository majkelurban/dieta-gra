require "rails_helper"

RSpec.describe "Account password", type: :request do
  let(:user) { create_user }
  let(:good) { { current_password: "secret123", password: "newpassword1", password_confirmation: "newpassword1" } }

  before { sign_in(user) }

  it "changes the password and signs out other sessions" do
    other = user.sessions.create!(user_agent: "x", ip_address: "1.2.3.4")
    patch account_password_path, params: good
    expect(response).to redirect_to(profile_path)
    expect(user.reload.authenticate("newpassword1")).to be_truthy
    expect(Session.exists?(other.id)).to be(false)
    get profile_path
    expect(response).to have_http_status(:ok)
  end

  it "rejects a wrong current password" do
    patch account_password_path, params: good.merge(current_password: "nope")
    expect(user.reload.authenticate("secret123")).to be_truthy
  end

  it "rejects a short password" do
    patch account_password_path, params: good.merge(password: "short", password_confirmation: "short")
    expect(user.reload.authenticate("secret123")).to be_truthy
  end

  it "rejects a mismatched confirmation" do
    patch account_password_path, params: good.merge(password_confirmation: "different123")
    expect(user.reload.authenticate("secret123")).to be_truthy
  end

  it "rejects non-string parameters" do
    patch account_password_path, params: { current_password: "secret123", password: { a: "xxxxxxxxxxxx" }, password_confirmation: { a: "xxxxxxxxxxxx" } }
    expect(user.reload.authenticate("secret123")).to be_truthy
  end

  it "rejects a password over 72 bytes" do
    long = "ł" * 40
    patch account_password_path, params: good.merge(password: long, password_confirmation: long)
    expect(user.reload.authenticate("secret123")).to be_truthy
  end

  it "requires sign in" do
    delete session_path
    patch account_password_path, params: good
    expect(response).to redirect_to(new_session_path)
  end
end
