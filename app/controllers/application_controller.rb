class ApplicationController < ActionController::Base
  include Authentication
  before_action :require_onboarding
  after_action :stash_xp_toast
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  # A new account fills in the start survey first (goals, weight); guests never get here (authentication runs first).
  def require_onboarding
    redirect_to onboarding_path if Current.user && !Current.user.onboarded?
  end

  # XP earned in this request is shown as a toast on the next page (most actions redirect).
  def stash_xp_toast
    return unless response.redirect?

    flash[:xp] = { "xp" => Current.xp_gained, "level" => Current.level_up } if Current.xp_gained.to_i.positive?
    flash[:badges] = Array(Current.badges_gained).uniq if Current.badges_gained.present?
  end
end
