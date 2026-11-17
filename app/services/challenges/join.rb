module Challenges
  # A user joins a visible challenge that has not ended. Joining twice returns the same participation.
  # Errors: :user_required, :not_found, :ended.
  class Join
    Result = Data.define(:participation, :error) do
      def success? = error.nil?
    end

    def self.call(user:, challenge_id:)
      return Result.new(nil, :user_required) if user.nil?

      challenge = Challenge.visible_to(user).find_by(id: challenge_id.to_s)
      return Result.new(nil, :not_found) if challenge.nil?
      return Result.new(nil, :ended) if challenge.ends_on < FoodLog::Entries.today_for(user)

      p = ChallengeParticipation.find_or_create_by!(user:, challenge:) { _1.joined_at = Time.current }
      Result.new(p, nil)
    rescue ActiveRecord::RecordNotUnique
      Result.new(ChallengeParticipation.find_by(user:, challenge:), nil)
    end
  end
end
