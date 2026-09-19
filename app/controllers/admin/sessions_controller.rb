class Admin::SessionsController < ApplicationController
  layout "admin"

  # Sign-in has to work while the site is in maintenance/locked mode,
  # or nobody could get in to turn it off.
  skip_before_action :enforce_site_status

  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_admin_session_path, alert: "Bahut zyada attempts ho gaye. Thodi der baad phir try kijiye." }

  def new
    redirect_to admin_root_path if current_admin
  end

  def create
    admin = AdminUser.find_by(email: params[:email].to_s.strip.downcase)
    if admin&.authenticate(params[:password])
      reset_session
      session[:admin_user_id] = admin.id
      redirect_to admin_root_path, notice: "Welcome back, #{admin.name}."
    else
      flash.now[:alert] = "Email ya password galat hai."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to new_admin_session_path, notice: "Signed out."
  end
end
