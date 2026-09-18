class Admin::BaseController < ApplicationController
  layout "admin"

  # The admin panel must always work so a maintenance/hosting lock can
  # be turned back off - it can't be gated by the very switch it edits.
  skip_before_action :enforce_site_status

  before_action :require_admin

  private

  def require_admin
    redirect_to new_admin_session_path, alert: "Please sign in." unless current_admin
  end
end
