module SignInHelpers
  # Signs in through the real login endpoint (request specs). Uses the default test password.
  def sign_in(user = nil)
    email = user ? user.email_address : "a@example.com"
    post session_path, params: { email_address: email, password: "secret123" }
  end
end

RSpec.configure { |c| c.include SignInHelpers, type: :request }
