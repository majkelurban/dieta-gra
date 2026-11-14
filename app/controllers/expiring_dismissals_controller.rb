# "Schowaj na dziś": hides the expiring-products bar until tomorrow (a cookie holding today's date).
class ExpiringDismissalsController < ApplicationController
  COOKIE = :expiring_hidden_on

  def create
    cookies[COOKIE] = { value: Date.current.iso8601, expires: Time.current.end_of_day, httponly: true, same_site: :lax }
    redirect_back_or_to plan_path, status: :see_other
  end
end
