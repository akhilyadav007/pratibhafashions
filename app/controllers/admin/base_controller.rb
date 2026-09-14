class Admin::BaseController < ApplicationController
  layout "admin"

  before_action :require_admin

  private

  def require_admin
    redirect_to new_admin_session_path, alert: "Please sign in." unless current_admin
  end
end
