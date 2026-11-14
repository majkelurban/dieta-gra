module Shopping
  # Builds a shopping list for the user's plan between `from` and `to` (dates, at most MAX_DAYS apart).
  # For every not-eaten planned meal it takes what the meal needs (Pantry::Needs; a product entry needs
  # its own grams), adds it up per product and subtracts what the pantry can cover (stock that is not
  # reserved for meals OUTSIDE this range). The rest is rounded UP to whole packages (the smallest
  # package of the product; none = exact amount, rounded up to 1 g / 1 pc). Items carry the meals
  # they are for. Meals that cannot be calculated are skipped and counted in `skipped`.
  #
  # Result: `list` (persisted when success), `skipped`, `error` (:user_required, :invalid_range,
  # :too_long, :nothing_to_buy) and `success?`.
  class Generate
    MAX_DAYS = 31

    Result = Data.define(:list, :skipped, :error) do
      def success? = error.nil?
    end
    Need = Struct.new(:product, :grams, :entries)

    def self.call(...) = new(...).call

    def initialize(user:, from:, to:, name: nil)
      @user = user
      @from = from
      @to = to
      @name = name
    end

    def call
      return fail_with(:user_required) if @user.nil?
      return fail_with(:invalid_range) unless @from.is_a?(Date) && @to.is_a?(Date) && @to >= @from
      return fail_with(:too_long) if (@to - @from).to_i >= MAX_DAYS

      needs, skipped = Shopping::Needed.call(user: @user, from: @from, to: @to)
      lines = needs.filter_map { build_line(_1) }
      return Result.new(list: nil, skipped:, error: :nothing_to_buy) if lines.empty?

      list = nil
      ShoppingList.transaction do
        list = @user.shopping_lists.create!(name: @name.presence || default_name, from_date: @from, to_date: @to)
        Shopping::Fill.call(list:, lines:, start_at: 0)
      end
      Result.new(list:, skipped:, error: nil)
    end

    private

    def build_line(need)
      Shopping::Line.for(user: @user, need:, from: @from, to: @to)
    end

    def default_name = "#{@from.iso8601} – #{@to.iso8601}"

    def fail_with(error) = Result.new(list: nil, skipped: [], error:)
  end
end
