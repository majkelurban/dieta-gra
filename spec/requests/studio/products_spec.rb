require "rails_helper"

RSpec.describe "Studio products", type: :request do
  let!(:creator) { create_user(email_address: "c@example.com", role: "creator") }
  let!(:admin) { create_user(email_address: "d@example.com", role: "admin") }
  let!(:u1) { create_user(email_address: "u1@example.com") }
  let!(:u2) { create_user(email_address: "u2@example.com") }
  let!(:global) { create_product(name: "Egg") }

  it "403s a normal user" do
    sign_in(u1)
    get studio_products_path
    expect(response).to have_http_status(:forbidden)
    get studio_piece_suggestions_path
    expect(response).to have_http_status(:forbidden)
  end

  it "lists candidates owned by 2+ users, hides who, and promotes once" do
    create_product(name: "Skyr", owner: u1)
    expect(Products::PromotionCandidates.call).to be_empty
    create_product(name: "skyr", owner: u2)
    create_product(name: "Egg", owner: u1)
    create_product(name: "Egg", owner: u2)
    expect(Products::PromotionCandidates.call.map(&:name).map(&:downcase)).to eq(%w[skyr])
    sign_in(creator)
    get studio_products_path
    expect(response.body).not_to include("u1@example.com")
    expect(Nokogiri::HTML(response.body).at_css("[data-candidate]").text).to include("2")
    source = Products::PromotionCandidates.call.first.sample
    expect { post promote_studio_products_path(source_id: source.id) }.to change { Product.global.count }.by(1)
    expect(Product.global.find_by(name: "skyr", quality: "estimate")).to be_present
    expect { post promote_studio_products_path(source_id: source.id) }.not_to change(Product, :count)
    expect(Products::PromotionCandidates.call).to be_empty
  end

  it "edits a global product, only admins set usda, refuses private ones" do
    sign_in(creator)
    patch studio_product_path(global), params: { product: { name: "Egg", kcal_100g: "150", protein_100g: "13", fat_100g: "10", carbs_100g: "1" } }
    expect(global.reload.kcal_100g.to_i).to eq(150)
    patch studio_product_path(global), params: { product: { name: "Egg", kcal_100g: "150", protein_100g: "13", fat_100g: "10", carbs_100g: "1", quality: "usda" } }
    expect(response).to have_http_status(:forbidden)
    patch studio_product_path(global), params: { product: { name: "Egg", kcal_100g: "9999", protein_100g: "13", fat_100g: "10", carbs_100g: "1" } }
    expect(response).to have_http_status(:unprocessable_content)
    mine = create_product(name: "Mine", owner: u1)
    get edit_studio_product_path(mine)
    expect(response).to have_http_status(:not_found)
  end

  it "reviews piece weight suggestions" do
    expect(Products::SuggestPieceWeight.call(user: u1, product: create_product(name: "P", owner: u1), grams: "50")).to be_nil
    expect(Products::SuggestPieceWeight.call(user: u1, product: global, grams: "abc")).to be_nil
    s1 = Products::SuggestPieceWeight.call(user: u1, product: global, grams: "55,5")
    Products::SuggestPieceWeight.call(user: u1, product: global, grams: "60")
    s2 = Products::SuggestPieceWeight.call(user: u2, product: global, grams: "58")
    expect(ProductPieceSuggestion.count).to eq(2)
    sign_in(creator)
    get studio_piece_suggestions_path
    expect(response.body).to include("Egg")
    delete studio_piece_suggestion_path(s2)
    expect(ProductPieceSuggestion.count).to eq(1)
    patch studio_piece_suggestion_path(s1)
    expect(global.reload.grams_per_piece.to_f).to eq(60.0)
    expect(ProductPieceSuggestion.count).to eq(0)
  end
end
