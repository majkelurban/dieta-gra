module Products
  # The products the user logged most recently (newest first, each product once), limited to ones
  # the user can still see. Read-only.
  class Recent
    LIMIT = 8

    def self.call(...) = new(...).call

    def initialize(user:, limit: LIMIT)
      @user = user
      @limit = limit.to_i.clamp(1, LIMIT)
    end

    def call
      return [] if @user.nil?

      ids = FoodLogEntry.where(user_id: @user.id, kind: "product", product_id: Product.visible_to(@user).select(:id))
                        .group(:product_id).order(Arel.sql("MAX(food_log_entries.created_at) DESC, food_log_entries.product_id"))
                        .limit(@limit).pluck(:product_id)
      products = Product.includes(:category).where(id: ids).index_by(&:id)
      ids.filter_map { products[_1] }
    end
  end
end
