class Admin::DashboardController < Admin::BaseController
  def index
    @open_batches = Batch.open_for_registration.to_a
    @money_collected_paise = Registration.where(status: "paid").sum(:amount_paise)
    @balance_outstanding_paise = Registration.total_balance_due_paise(Registration.paid.includes(:batch))
    @recent_registrations_count = Registration.where(created_at: 7.days.ago..).count
    @new_staff_applications_count = StaffApplication.where(status: "received").count
  end
end
