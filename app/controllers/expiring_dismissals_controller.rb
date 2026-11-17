# "Schowaj na dziś": hides the expiring-products bar until tomorrow (a cookie holding today's date).
class ExpiringDismissalsController < ApplicationController
  COOKIE = :expiring_hidden_on

  def create
    cookies[COOKIE] = { value: FoodLog::Entries.today_for(Current.user).iso8601, expires: Time.use_zone(Current.user.time_zone) { Time.current.end_of_day }, httponly: true, same_site: :lax }
    redirect_back_or_to root_path, status: :see_other
  end
end
