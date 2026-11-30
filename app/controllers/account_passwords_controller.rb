# Changes the signed-in user's password. Needs the current password; other sessions are signed out.
class AccountPasswordsController < ApplicationController
  rate_limit to: 10, within: 3.minutes, only: :update, with: -> { redirect_to profile_path, alert: t("account_password.errors.try_again_later"), status: :see_other }

  def update
    user = Current.user
    current, pw, conf = params.values_at(:current_password, :password, :password_confirmation)
    return fail_with(:invalid) unless [ current, pw, conf ].all?(String)

    if !user.authenticate(current)
      fail_with(:wrong_current)
    elsif pw.length < User::MIN_PASSWORD_LENGTH
      fail_with(:too_short)
    elsif pw.bytesize > 72
      fail_with(:too_long)
    elsif pw != conf
      fail_with(:mismatch)
    elsif user.update(password: pw, password_confirmation: conf)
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
