module Studio
  # Admin only: list users and change their role.
  class UsersController < BaseController
    before_action :require_admin

    def index
      @users = User.order(created_at: :desc).limit(LIST_LIMIT).to_a
    end

    def update
      result = ::Users::SetRole.call(actor: Current.user, user: User.find(params[:id]), role: params[:role])
      redirect_to studio_users_path, status: :see_other, **(result.success? ? { notice: t("studio.users.saved") } : { alert: t("studio.users.errors.#{result.error}") })
    end
  end
end
