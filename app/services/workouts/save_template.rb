module Workouts
  # One submit of the template editor: saves the name and every set count, then at most one action
  # (add an exercise, remove / move one item). Items are renumbered 1..n afterwards.
  class SaveTemplate
    def self.call(...) = new(...).call

    def initialize(user:, template:, name: nil, sets: {}, add: nil, remove: nil, up: nil, down: nil)
      @user = user
      @template = template
      @name = name
      @sets = sets.is_a?(Hash) ? sets : {}
      @add = add.to_s
      @remove = remove.to_s
      @up = up.to_s
      @down = down.to_s
    end

    def call
      return false unless @template.user_id == @user.id

      WorkoutTemplate.transaction do
        @template.update(name: @name.to_s.squish) if @name
        items = @template.items.to_a
        @sets.each do |id, n|
          item = items.find { _1.id == id.to_s }
          item&.update(target_sets: n.to_s.to_i) if n.to_s.match?(/\A\d{1,2}\z/)
        end
        act(items)
        @template.items.reload.each_with_index { |item, i| item.update_columns(position: i + 1) }
      end
      @template.errors.empty?
    end

    private

    def act(items)
      if @add.present?
        exercise = Exercise.visible_to(@user).find_by(id: @add)
        @template.items.create!(exercise:, position: items.size + 1) if exercise
      elsif @remove.present?
        items.find { _1.id == @remove }&.destroy
      elsif @up.present? || @down.present?
        id = @up.presence || @down
        i = items.index { _1.id == id }
        j = @up.present? ? i && i - 1 : i && i + 1
        return if i.nil? || j.nil? || j.negative? || j >= items.size

        items[i].update_columns(position: j + 1)
        items[j].update_columns(position: i + 1)
      end
    end
  end
end
