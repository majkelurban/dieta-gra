require "rails_helper"

RSpec.describe "Home" do
  it "redirects guests to login" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end
end
