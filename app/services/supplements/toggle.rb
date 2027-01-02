module Supplements
  # Ticks or unticks "taken" for one slot (morning, noon, evening) of one day. Ticking takes that slot's units off the
  # stock (never below zero); unticking puts back exactly what was taken. Only today and the last 7 days.
  # Errors: :user_required, :not_found, :bad_date, :bad_slot (unknown slot or nothing to take in it).
  class Toggle
    WINDOW = 7

    def self.call(...) = new(...).call

    def initialize(user:, supplement:, slot: nil, date: :today)
      @user = user
      @supplement = supplement
      @slot = slot
      @date = date == :today ? (user && FoodLog::Entries.today_for(user)) : date
    end

    def call
      today = FoodLog::Entries.today_for(@user) if @user
      return Result.new(supplement: nil, error: :user_required) if @user.nil?
      return Result.new(supplement: nil, error: :bad_date) unless @date.is_a?(Date) && @date <= today && @date >= today - WINDOW

      record = @user.supplements.active.find_by(id: @supplement&.id)
      return Result.new(supplement: nil, error: :not_found) if record.nil?

      slot = @slot.presence || record.slots.first
      return Result.new(supplement: record, error: :bad_slot) unless Supplement::TIMES.include?(slot) && record.units_for(slot).positive?

      record.with_lock do
        log = record.logs.find_by(taken_on: @date, slot:)
        if log
          record.update!(stock: record.stock + log.amount) if record.stock
          log.destroy!
          Game::Hooks.supplement_undone(@user, log)
        else
          taken = record.stock ? [ record.stock, record.units_for(slot) ].min : 0
          created = record.logs.create!(user: @user, taken_on: @date, slot:, amount: taken)
          Game::Hooks.supplement_taken(@user, created)
          record.update!(stock: record.stock - taken) if record.stock
        end
      end
      Result.new(supplement: record, error: nil)
    end
  end
end
