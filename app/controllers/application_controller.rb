class ApplicationController < ActionController::Base
  include Authentication
  after_action :stash_xp_toast
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  # XP earned in this request is shown as a toast on the next page (most actions redirect).
  def stash_xp_toast
    return unless response.redirect? && Current.xp_gained.to_i.positive?

    flash[:xp] = { "xp" => Current.xp_gained, "level" => Current.level_up }
  end
end
