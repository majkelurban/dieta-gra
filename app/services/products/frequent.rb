module Products
  # The products the user logged most often (at least MIN_USES times, most used first, ties by the
  # newest use), limited to ones the user can still see. Read-only.
  class Frequent
    LIMIT = 5
    MIN_USES = 2

    def self.call(...) = new(...).call

    def initialize(user:, limit: LIMIT)
      @user = user
      @limit = limit.to_i.clamp(1, LIMIT)
    end

    def call
      return [] if @user.nil?

      ids = FoodLogEntry.where(user_id: @user.id, kind: "product", product_id: Product.visible_to(@user).select(:id))
                        .group(:product_id).having("COUNT(*) >= ?", MIN_USES)
                        .order(Arel.sql("COUNT(*) DESC, MAX(food_log_entries.created_at) DESC, food_log_entries.product_id"))
                        .limit(@limit).pluck(:product_id)
      products = Product.includes(:category).where(id: ids).index_by(&:id)
      ids.filter_map { products[_1] }
    end
  end
end
