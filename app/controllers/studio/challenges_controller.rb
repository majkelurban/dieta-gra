module Studio
  class ChallengesController < BaseController
    before_action :set_challenge, only: %i[edit update destroy publish unpublish]
    FIELDS = %i[name description starts_on ends_on metric comparator threshold days_required].freeze

    def index
      @challenges = scope.order(starts_on: :desc).limit(LIST_LIMIT).to_a
      @joined = ChallengeParticipation.where(challenge_id: @challenges.map(&:id)).group(:challenge_id).count
      @finished = ChallengeParticipation.where(challenge_id: @challenges.map(&:id)).where.not(finished_at: nil).group(:challenge_id).count
    end

    def new
      @challenge = Challenge.new(starts_on: Date.current, ends_on: Date.current + 20, rules: { "metric" => "protein", "comparator" => "min", "threshold" => 110, "days_required" => 21 })
    end

    def create
      result = ::Challenges::Save.call(user: Current.user, **form.to_h.symbolize_keys)
      return redirect_to(edit_studio_challenge_path(result.challenge), status: :see_other, notice: t("studio.challenges.created")) if result.success?

      @challenge = result.challenge
      render :new, status: :unprocessable_content
    end

    def edit; end

    def update
      result = ::Challenges::Save.call(user: Current.user, challenge: @challenge, **form.to_h.symbolize_keys)
      return redirect_to(edit_studio_challenge_path(@challenge), status: :see_other, notice: t("studio.recipes.saved")) if result.success?

      flash.now[:alert] = t("studio.challenges.locked") if result.error == :locked
      render :edit, status: :unprocessable_content
    end

    def destroy
      @challenge.destroy
      redirect_to studio_challenges_path, status: :see_other, notice: t("studio.challenges.deleted")
    end

    def publish
      ::Challenges::SetVisibility.call(user: Current.user, challenge: @challenge, public: true)
      redirect_to edit_studio_challenge_path(@challenge), status: :see_other, notice: t("studio.challenges.published")
    end

    def unpublish
      ::Challenges::SetVisibility.call(user: Current.user, challenge: @challenge, public: false)
      redirect_to edit_studio_challenge_path(@challenge), status: :see_other, notice: t("studio.challenges.unpublished")
    end

    private

    def scope = Current.user.admin? ? Challenge.all : Current.user.challenges

    def set_challenge = @challenge = scope.find(params[:id])

    def form = params.expect(challenge: FIELDS)
  end
end
