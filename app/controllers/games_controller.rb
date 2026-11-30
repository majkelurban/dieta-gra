# The gamification screen: level, XP, recent awards and the switches (module, sound, vibration). Everything about the
# game lives here so that someone who does not care about it never sees it (the Plan screen has one small chip at most).
class GamesController < ApplicationController
  def show
    @enabled = Current.user.module_enabled?(:gamification)
    @profile = Current.user.game_profile || UserGameProfile.new
    @progress = Game::Level.progress(@profile.xp_total)
    @events = Current.user.game_events.order(created_at: :desc).limit(15)
    @quests = Game::Quests.for(Current.user, FoodLog::Entries.today_for(Current.user))
    @streak = Game::Streak.call(user: Current.user) if @enabled
    if @enabled
      Game::Hooks.bosses(Current.user)
      @bosses = Current.user.game_bosses.order(:position).to_a
      game_bosses = Game::Bosses.new(user: Current.user)
      live = @bosses.find { !_1.defeated? }
      @boss_best = game_bosses.progress_value(live&.mode) if live && live.mode != "maintain"
      @season_days = game_bosses.season_days(live) if live&.mode == "maintain"
    end
    @earned = Current.user.achievements.index_by(&:slug).slice(*Game::Achievements::BY_SLUG.keys) if @enabled
    @training_days = Current.user.user_goal&.training_days.to_a
  end

  def update
    Users::SetModule.call(user: Current.user, name: "gamification", enabled: params[:enabled] == "1") if params.key?(:enabled)
    if params.key?(:training_days_form)
      goal = Current.user.user_goal || Current.user.create_user_goal!
      days = params.permit(training_days: [])[:training_days].to_a.filter_map { Integer(_1, exception: false) }
      goal.update!(training_days: days.select { _1.between?(0, 6) }.uniq.sort)
      begin
        Game::SyncQuests.call(user: Current.user, date: FoodLog::Entries.today_for(Current.user))
      rescue StandardError => e
        Rails.error.report(e, handled: true, context: { source: "game" })
      end
    end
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
