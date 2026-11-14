require "rails_helper"

RSpec.describe "Studio access and roles", type: :request do
  let!(:user) { create_user }
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:admin) { create_user(email_address: "d@example.com", role: "admin") }

  it "redirects anonymous users to login" do
    get studio_root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "gives 403 to a normal user and 200 to a creator and an admin" do
    sign_in(user)
    get studio_root_path
    expect(response).to have_http_status(:forbidden)
    delete session_path
    sign_in(creator)
    get studio_root_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-studio-nav")
    delete session_path
    sign_in(admin)
    get studio_root_path
    expect(response).to have_http_status(:ok)
  end

  it "lets only an admin see and change roles" do
    sign_in(creator)
    get studio_users_path
    expect(response).to have_http_status(:forbidden)
    patch studio_user_path(user), params: { role: "admin" }
    expect(user.reload.role).to eq("user")
    delete session_path
    sign_in(admin)
    get studio_users_path
    expect(response).to have_http_status(:ok)
    patch studio_user_path(user), params: { role: "creator" }
    expect(user.reload.role).to eq("creator")
  end

  it "rejects bad roles and self-demotion" do
    expect(Users::SetRole.call(actor: admin, user:, role: "root").error).to eq(:bad_role)
    expect(Users::SetRole.call(actor: admin, user: admin, role: "user").error).to eq(:self_demote)
    expect(Users::SetRole.call(actor: creator, user:, role: "admin").error).to eq(:forbidden)
    expect(Users::SetRole.call(actor: nil, user:, role: "admin").error).to eq(:forbidden)
    expect([ user.reload.role, admin.reload.role ]).to eq(%w[user admin])
  end
end
