# Changes the signed-in user's password. Needs the current password; other sessions are signed out.
class AccountPasswordsController < ApplicationController
  def update
    user = Current.user
    if !user.authenticate(params[:current_password].to_s)
      fail_with(:wrong_current)
    elsif params[:password].to_s.length < User::MIN_PASSWORD_LENGTH
      fail_with(:too_short)
    elsif params[:password] != params[:password_confirmation]
      fail_with(:mismatch)
    elsif user.update(password: params[:password], password_confirmation: params[:password_confirmation])
      user.sessions.where.not(id: Current.session.id).destroy_all
      redirect_to profile_path, notice: t("account_password.done"), status: :see_other
    else
      fail_with(:invalid)
    end
  end

  private

  def fail_with(reason)
    redirect_to profile_path, alert: t("account_password.errors.#{reason}", min: User::MIN_PASSWORD_LENGTH), status: :see_other
  end
end
