require "rails_helper"

RSpec.describe "Piece weight suggestion form", type: :request do
  let!(:user) { create_user(email_address: "u@example.com") }
  let!(:egg) { create_product(name: "Egg") }

  it "stores a suggestion for a global product and refuses garbage" do
    sign_in(user)
    post product_piece_suggestions_path, params: { product_id: egg.id, piece_grams: "60", date: Date.current.iso8601, meal_type: "lunch" }
    expect(ProductPieceSuggestion.find_by(user:, product: egg).grams).to eq(60)
    post product_piece_suggestions_path, params: { product_id: egg.id, piece_grams: "abc", date: Date.current.iso8601, meal_type: "lunch" }
    expect(flash[:alert]).to be_present
  end

  it "shows the form on the amount screen" do
    sign_in(user)
    get new_product_log_path(product_id: egg.id, date: Date.current.iso8601, meal_type: "lunch")
    expect(response.body).to include(product_piece_suggestions_path)
  end
end
