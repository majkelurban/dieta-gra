class AddCountedInPiecesToProducts < ActiveRecord::Migration[8.1]
  def change
    # Products that people count in pieces (eggs): the pantry keeps and shows pieces for them.
    # grams_per_piece stays a hint for the planner (rounding to whole pieces); it is required here
    # so a recipe amount can be converted to pieces.
    add_column :products, :counted_in_pieces, :boolean, null: false, default: false
    add_check_constraint :products, "NOT counted_in_pieces OR grams_per_piece IS NOT NULL",
                         name: "products_counted_in_pieces_check"
  end
end
