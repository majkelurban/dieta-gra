module Supplements
  # Creates (supplement: nil) or updates one of the user's supplements. Numbers arrive as strings from the form;
  # a blank `stock` means "not tracked". Errors: :user_required, :not_found, :invalid.
  class Save
    ATTRS = %i[name dose morning_units noon_units evening_units stock reorder_days].freeze

    def self.call(...) = new(...).call

    def initialize(user:, supplement: nil, **attrs)
      @user = user
      @supplement = supplement
      @attrs = attrs.slice(*ATTRS)
    end

    def call
      return Result.new(supplement: nil, error: :user_required) if @user.nil?

      record = @supplement ? @user.supplements.active.find_by(id: @supplement.id) : @user.supplements.build(position: (@user.supplements.maximum(:position) || -1) + 1)
      return Result.new(supplement: nil, error: :not_found) if record.nil?

      record.assign_attributes(@attrs.transform_values { _1.is_a?(String) ? _1.strip.tr(",", ".") : _1 }.then { |a| a[:stock] == "" ? a.merge(stock: nil) : a })
      record.save ? Result.new(supplement: record, error: nil) : Result.new(supplement: record, error: :invalid)
    rescue ActiveRecord::RecordNotUnique
      record.errors.add(:name, :taken)
      Result.new(supplement: record, error: :invalid)
    end
  end
end
