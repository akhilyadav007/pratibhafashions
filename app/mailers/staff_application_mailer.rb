class StaffApplicationMailer < ApplicationMailer
  def new_application(staff_application)
    @staff_application = staff_application
    mail to: AdminUser.pluck(:email), subject: "Nayi job application — #{staff_application.role}"
  end
end
