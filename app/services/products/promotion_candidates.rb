module Products
  # Private products with the same name (case-insensitive) owned by at least MIN_USERS different users and not yet in
  # the global catalogue. Shows the name and the number of users only, never who. `sample` is the newest such product,
  # the base for the promoted one.
  class PromotionCandidates
    MIN_USERS = 2
    Candidate = Data.define(:name, :users_count, :sample)

    def self.call
      globals = Product.global.pluck(:name).to_set(&:downcase)
      names = Product.where.not(owner_user_id: nil).group("lower(name)").having("COUNT(DISTINCT owner_user_id) >= ?", MIN_USERS).pluck(Arel.sql("lower(name)"))
      return [] if names.empty?

      Product.where.not(owner_user_id: nil).where("lower(name) IN (?)", names).order(created_at: :desc).to_a.group_by { _1.name.downcase }.filter_map do |key, list|
        next if globals.include?(key)

        count = list.map(&:owner_user_id).uniq.size
        Candidate.new(name: list.first.name, users_count: count, sample: list.first) if count >= MIN_USERS
      end.sort_by { [ -_1.users_count, _1.name ] }
    end
  end
end
