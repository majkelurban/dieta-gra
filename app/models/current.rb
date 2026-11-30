class Current < ActiveSupport::CurrentAttributes
  attribute :session
  # Set by Game::Award while a request runs; the layout turns it into the XP toast.
  attribute :xp_gained, :level_up, :badges_gained
  delegate :user, to: :session, allow_nil: true
end
