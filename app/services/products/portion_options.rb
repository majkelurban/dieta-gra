module Products
  # Ready-made amounts to pick when logging a product, so nobody has to type a number: whole
  # pieces (only for products counted in pieces), the product's own packages (without a brand
  # variant, as their numbers differ) and 50/100/150/200 g. Options with the same grams appear once,
  # the first kind wins. Each option has its `totals` (kcal and macros for that amount).
  # Read-only. Pass a product with its packages preloaded to avoid an extra query.
  class PortionOptions
    GRAMS = [ 50, 100, 150, 200 ].freeze
    MAX_PIECES = 3
    Totals = Data.define(:kcal, :protein, :fat, :carbs)
    # kind: :piece (count), :package (name) or :grams
    Option = Data.define(:kind, :name, :count, :grams, :totals)

    def self.call(...) = new(...).call

    # piece_grams: the weight of one piece for this user (see Products::PieceWeight); defaults to the product's own.
    def initialize(product:, piece_grams: nil)
      @product = product
      @piece_grams = piece_grams || (product&.counted_in_pieces ? product.grams_per_piece : nil)
    end

    def call
      return [] if @product.nil?

      (pieces + packages + standard).uniq(&:grams)
    end

    private

    def pieces
      return [] unless @piece_grams

      (1..MAX_PIECES).map { |n| option(:piece, count: n, grams: @piece_grams * n) }
    end

    def packages
      @product.packages.reject(&:variant_id).sort_by(&:grams).map { option(:package, name: _1.name, grams: _1.grams) }
    end

    def standard = GRAMS.map { option(:grams, grams: BigDecimal(_1)) }

    def option(kind, grams:, name: nil, count: nil)
      per = ->(v) { ((v || 0) * grams / 100).round(1) }
      Option.new(kind:, name:, count:, grams: grams.to_d.round(2),
                 totals: Totals.new(kcal: per.(@product.kcal_100g), protein: per.(@product.protein_100g),
                                    fat: per.(@product.fat_100g), carbs: per.(@product.carbs_100g)))
    end
  end
end
