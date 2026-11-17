class ChallengesController < ApplicationController
  def index
    @challenges = Challenge.public_challenges.where(ends_on: FoodLog::Entries.today_for(Current.user)..).includes(:author).order(:ends_on).limit(100).to_a
    @mine = Current.user.challenge_participations.includes(:challenge, :user).to_a.each { |p| p.define_singleton_method(:result) { @result ||= Challenges::Progress.stored(self) } }
  end

  def join
    result = Challenges::Join.call(user: Current.user, challenge_id: params[:id])
    redirect_to challenges_path, status: :see_other, **(result.success? ? { notice: t("challenges.joined") } : { alert: t("challenges.errors.#{result.error}") })
  end
end
