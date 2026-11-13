module Products
  # Products a user can log: global ones and the user's own (`Product.visible_to`), by name
  # (case-insensitive substring, LIKE wildcards in the query are escaped), ordered by name.
  # A blank query returns the first `limit` products. Read-only; the category is preloaded.
  class Search
    LIMIT = 50

    def self.call(...) = new(...).call

    def initialize(user:, query: nil, limit: LIMIT)
      @user = user
      @query = query.to_s.squish
      @limit = limit.to_i.clamp(1, LIMIT)
    end

    def call
      return Product.none if @user.nil?

      scope = Product.visible_to(@user).includes(:category).order(:name).limit(@limit)
      return scope if @query.empty?

      scope.where("products.name ILIKE ?", "%#{Product.sanitize_sql_like(@query.first(100))}%")
    end
  end
end
