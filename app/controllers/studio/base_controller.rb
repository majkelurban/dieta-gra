module Studio
  # Everything under /studio: creators and admins only (403 for everyone else), own dense layout.
  class BaseController < ApplicationController
    layout "studio"
    before_action :require_creator

    private

    def require_creator
      head :forbidden unless Current.user&.can_edit_catalog?
    end

    def require_admin
      head :forbidden unless Current.user&.admin?
    end
  end
end
