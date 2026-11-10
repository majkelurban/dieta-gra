require "rails_helper"

RSpec.describe "PWA" do
  it "serves the manifest" do
    get pwa_manifest_path(format: :json)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["name"]).to be_present
  end

  it "serves the service worker" do
    get pwa_service_worker_path(format: :js)
    expect(response).to have_http_status(:ok)
  end
end
