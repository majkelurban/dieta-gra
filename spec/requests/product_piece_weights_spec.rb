require "rails_helper"

RSpec.describe "Piece weight from the amount screen", type: :request do
  let(:user) { create_user }
  let!(:egg) { create_product(owner: nil, name: "Egg", kcal_100g: 140) }

  before { sign_in(user) }

  it "shows the link only while the product has no piece weight, and piece tiles after one save" do
    get new_product_log_path(meal_type: "breakfast", product_id: egg.id)
    expect(response.body).to include(new_product_piece_weight_path(product_id: egg.id, meal_type: "breakfast", date: user_today(user).iso8601).gsub("&", "&amp;"))
    expect(response.body).not_to include("1 szt.")

    post product_piece_weights_path, params: { product_id: egg.id, meal_type: "breakfast", grams_per_piece: "60,5" }
    expect(response).to redirect_to(new_product_log_path(product_id: egg.id, date: user_today(user).iso8601, meal_type: "breakfast"))
    follow_redirect!
    expect(response.body).to include("2 szt.")
    expect(response.body).not_to include("product_piece_weights/new")
  end

  it "plans pieces typed in using the suggested weight" do
    post product_piece_weights_path, params: { product_id: egg.id, meal_type: "breakfast", grams_per_piece: "60" }
    post product_logs_path, params: { product_id: egg.id, meal_type: "breakfast", custom_grams: "2", custom_unit: "pcs" }
    expect(user.meal_plan_entries.last.grams).to eq(120)
  end

  it "re-renders with an error on a bad weight" do
    post product_piece_weights_path, params: { product_id: egg.id, meal_type: "breakfast", grams_per_piece: "abc" }
    expect(response).to have_http_status(:unprocessable_content)
    expect(ProductPieceSuggestion.count).to eq(0)
  end

  it "404s on other people's products and bad context" do
    secret = create_product(owner: create_user(email_address: "o@example.com"), name: "Secret")
    get new_product_piece_weight_path(product_id: secret.id, meal_type: "snack")
    expect(response).to have_http_status(:not_found)
    get new_product_piece_weight_path(product_id: egg.id, meal_type: "brunch")
    expect(response).to have_http_status(:not_found)
  end
end
