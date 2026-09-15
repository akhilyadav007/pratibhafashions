class StaffApplicationsController < ApplicationController
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> {
               @staff_application = StaffApplication.new(staff_application_params)
               flash.now[:alert] = "Bahut zyada attempts ho gaye. Thodi der baad phir try kijiye."
               render :new, status: :too_many_requests
             }

  def new
    @staff_application = StaffApplication.new
  end

  def create
    # Honeypot: a real visitor never sees or fills this field (hidden
    # off-screen). A bot that fills every field trips it. Pretend
    # success without saving anything, so the bot doesn't learn to
    # look for a different tell.
    if params[:nickname].present?
      return redirect_to work_with_us_thanks_path
    end

    @staff_application = StaffApplication.new(staff_application_params)
    if @staff_application.save
      StaffApplicationMailer.new_application(@staff_application).deliver_later
      redirect_to work_with_us_thanks_path
    else
      render :new, status: :unprocessable_entity
    end
  end

  def thanks
  end

  private

  def staff_application_params
    params.require(:staff_application).permit(
      :name, :phone, :email, :city, :role, :years_experience,
      :current_work, :skills, :expected_salary, :portfolio_url, :about
    )
  end
end
