# The gamification screen: level, XP, recent awards and the switches (module, sound, vibration). Everything about the
# game lives here so that someone who does not care about it never sees it (the Plan screen has one small chip at most).
class GamesController < ApplicationController
  def show
    @enabled = Current.user.module_enabled?(:gamification)
    @profile = Current.user.game_profile || UserGameProfile.new
    @progress = Game::Level.progress(@profile.xp_total)
    @events = Current.user.game_events.order(created_at: :desc).limit(15)
  end

  def update
    Users::SetModule.call(user: Current.user, name: "gamification", enabled: params[:enabled] == "1") if params.key?(:enabled)
    if params.key?(:sound) || params.key?(:vibration)
      profile = Game::Recalculate.call(user: Current.user)
      attrs = {}
      attrs[:sound] = params[:sound] == "1" if params.key?(:sound)
      attrs[:vibration] = params[:vibration] == "1" if params.key?(:vibration)
      profile.update!(attrs)
    end
    redirect_to game_path, notice: t("game.saved"), status: :see_other
  end
end
