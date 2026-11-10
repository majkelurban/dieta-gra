require "rails_helper"

RSpec.describe "Passwords" do
  include ActiveJob::TestHelper

  let!(:user) { User.create!(email_address: "a@example.com", password: "secret123") }

  it "sends reset email for existing user" do
    expect { post passwords_path, params: { email_address: "a@example.com" } }
      .to have_enqueued_mail(PasswordsMailer, :reset)
    expect(response).to redirect_to(new_session_path)
  end

  it "does not reveal whether the email exists" do
    expect { post passwords_path, params: { email_address: "nobody@example.com" } }
      .not_to have_enqueued_mail(PasswordsMailer, :reset)
    expect(response).to redirect_to(new_session_path)
  end

  it "resets password with a valid token and drops sessions" do
    user.sessions.create!
    put password_path(user.password_reset_token),
        params: { password: "newsecret1", password_confirmation: "newsecret1" }
    expect(response).to redirect_to(new_session_path)
    expect(user.reload.authenticate("newsecret1")).to be_truthy
    expect(user.sessions.count).to eq(0)
  end

  it "rejects an invalid token" do
    get edit_password_path("bogus")
    expect(response).to redirect_to(new_password_path)
  end
end
