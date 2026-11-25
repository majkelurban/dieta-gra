module Game
  # Bosses of the goal (lose / gain a weight). Count = round(2 * sqrt(kg to go)), 3..20, thresholds evenly spread between the
  # current weight and the goal, the last boss is the finale. The best weight since the bosses were built defeats them in order.
  # Defeated bosses stay defeated and pay XP once. A goal change rebuilds only the bosses that are still alive, counted from
  # the current weight. Nothing here ever takes anything away from the user.
  class Bosses
    MIN = 3
    MAX = 20

    def self.call(...) = new(...).call

    def self.count_for(kg) = (2 * Math.sqrt(kg.to_f)).round.clamp(MIN, MAX)

    def initialize(user:)
      @user = user
    end

    def call
      @user.with_lock do
        goal = @user.user_goal
        mode = mode_for(goal&.goal_mode)
        weight = latest_weight
        next unless mode && goal.weight_goal_kg && weight

        rebuild(mode, goal.weight_goal_kg, weight) if stale?(mode, goal.weight_goal_kg)
        defeat(mode)
      end
    end

    # Best weight since the live bosses started (lowest for lose, highest for gain), else the latest one.
    def best(mode)
      since = @user.game_bosses.alive.minimum(:started_on)
      scope = @user.body_measurements.where.not(weight_kg: nil)
      scope = scope.where(measured_on: since..) if since
      mode == "lose" ? scope.minimum(:weight_kg) : scope.maximum(:weight_kg)
    end

    private

    def mode_for(goal_mode)
      case goal_mode
      when "lose", "lose_fast" then "lose"
      when "gain" then "gain"
      end
    end

    def latest_weight = @user.body_measurements.where.not(weight_kg: nil).order(measured_on: :desc).pick(:weight_kg)

    # Stale: no bosses yet, or the last one belongs to another mode or another goal weight (the last boss always sits on the goal).
    def stale?(mode, target)
      last = @user.game_bosses.order(:position).last
      last.nil? || last.mode != mode || last.to_value != target
    end

    def reached?(mode, target)
      latest = latest_weight
      mode == "lose" ? latest <= target : latest >= target
    end

    def rebuild(mode, target, weight)
      @user.game_bosses.alive.delete_all
      return if reached?(mode, target)

      @user.game_bosses.transaction do
        taken = @user.game_bosses.maximum(:position).to_i
        count = self.class.count_for((weight - target).abs)
        names = BossNames.pick(mode, count + taken_names(taken))[taken_names(taken), count]
        step = (target - weight).to_d / count
        count.times do |i|
          @user.game_bosses.create!(position: taken + i + 1, name: names[i], mode:, final: i == count - 1,
                                    from_value: (weight + step * i).round(1), to_value: i == count - 1 ? target : (weight + step * (i + 1)).round(1),
                                    started_on: FoodLog::Entries.today_for(@user))
        end
      end
    end

    # Names continue after the defeated ones, so a goal change does not bring the weakest boss back.
    def taken_names(taken) = [ taken, 0 ].max.clamp(0, 25 - MIN)

    def defeat(mode)
      value = best(mode)
      return unless value

      @user.game_bosses.alive.where(mode:).order(:position).each do |boss|
        break unless mode == "lose" ? value <= boss.to_value : value >= boss.to_value

        GameBoss.transaction do
          boss.update!(defeated_on: FoodLog::Entries.today_for(@user))
          Award.call(user: @user, kind: boss.final ? :boss_final : :boss, key: "boss:#{boss.id}", date: boss.defeated_on)
        end
      end
    end
  end
end
