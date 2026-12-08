require "csv"

class Admin::StaffApplicationsController < Admin::BaseController
  PER_PAGE = 50

  def index
    scope = StaffApplication.all
    scope = scope.where("name ILIKE :q OR phone ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
    scope = scope.where(role: params[:role]) if params[:role].present?
    scope = scope.where(status: params[:status]) if params[:status].present?
    scope = scope.where(payment_status: params[:payment]) if params[:payment].present?
    scope = scope.order(created_at: :desc)

    @page = [ params[:page].to_i, 1 ].max
    @total_count = scope.count
    @total_pages = [ (@total_count / PER_PAGE.to_f).ceil, 1 ].max
    @staff_applications = scope.limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
  end

  def show
    @staff_application = StaffApplication.find(params[:id])
  end

  # She should never mix up a job applicant with a paying registrant —
  # this is the only field she can change here, on purpose.
  def update
    @staff_application = StaffApplication.find(params[:id])
    if @staff_application.update(status: params.dig(:staff_application, :status))
      redirect_to admin_staff_application_path(@staff_application), notice: "Saved."
    else
      redirect_to admin_staff_application_path(@staff_application), alert: "Could not save."
    end
  end

  def print
    @staff_application = StaffApplication.find(params[:id])
  end

  def export
    apps = StaffApplication.order(created_at: :desc)
    csv = CSV.generate do |rows|
      rows << [ "Name", "Phone", "Email", "City", "Role", "Years exp", "Current work",
                "Expected salary", "Portfolio", "Status", "Fee (Rs)", "Fee payment", "Application no.",
                "Razorpay payment", "Paid at", "Applied at" ]
      apps.each do |a|
        rows << [ a.name, a.phone, a.email, a.city, a.role, a.years_experience, a.current_work,
                  a.expected_salary, a.portfolio_url, a.status, a.fee_rupees, a.payment_status, a.receipt,
                  a.razorpay_payment_id, a.paid_at, a.created_at ]
      end
    end
    send_data csv, filename: "staff-applications-#{Date.current}.csv"
  end
end
