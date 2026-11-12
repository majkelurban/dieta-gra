module Products
  # The products the user logged most recently (newest first, each product once), limited to ones
  # the user can still see. Read-only.
  class Recent
    LIMIT = 8

    def self.call(...) = new(...).call

    def initialize(user:, limit: LIMIT)
      @user = user
      @limit = [ limit.to_i, LIMIT ].min
    end

    def call
      return [] if @user.nil?

      ids = FoodLogEntry.where(user_id: @user.id, kind: "product").where.not(product_id: nil)
                        .group(:product_id).order(Arel.sql("MAX(food_log_entries.created_at) DESC")).limit(@limit * 2).pluck(:product_id)
      products = Product.visible_to(@user).includes(:category).where(id: ids).index_by(&:id)
      ids.filter_map { products[_1] }.first(@limit)
    end
  end
end
