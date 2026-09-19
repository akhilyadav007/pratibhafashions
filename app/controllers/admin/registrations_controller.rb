require "csv"

class Admin::RegistrationsController < Admin::BaseController
  PER_PAGE = 50

  def index
    scope = Registration.includes(:batch)
    scope = scope.where("name ILIKE :q OR phone ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
    scope = scope.where(status: params[:status]) if params[:status].present?
    scope = scope.where(preferred_slot: params[:slot]) if params[:slot].present?

    @dir = params[:dir] == "asc" ? "asc" : "desc"
    scope = scope.order(created_at: @dir)

    @page = [ params[:page].to_i, 1 ].max
    @total_count = scope.count
    @total_pages = [ (@total_count / PER_PAGE.to_f).ceil, 1 ].max
    @registrations = scope.limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
  end

  def show
    @registration = Registration.find(params[:id])
  end

  def new
    @registration = Registration.new
  end

  # Manual entry — she fills seats by phone too. Marking it paid here
  # counts toward the same seat_limit check as an online payment, since
  # Batch#full? just counts status: "paid" regardless of how it got there.
  def create
    batch = Batch.active.first
    unless batch
      return redirect_to new_admin_registration_path, alert: "No active batch — create one first."
    end

    @registration = batch.registrations.new(registration_params)
    @registration.receipt = Registration.generate_receipt

    if @registration.save
      redirect_to admin_registration_path(@registration), notice: "Registration added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @registration = Registration.find(params[:id])
  end

  def update
    @registration = Registration.find(params[:id])
    if @registration.update(registration_params)
      redirect_to admin_registration_path(@registration), notice: "Saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def print
    @registration = Registration.find(params[:id])
  end

  # The balance is collected in person; this records it as received so
  # the phone is free to register for new batches again.
  def balance_received
    registration = Registration.find(params[:id])
    due = registration.balance_due_paise
    if registration.paid? && due > 0
      note = "Balance ₹#{helpers.number_with_delimiter(due / 100)} received #{Time.current.strftime("%d %b %Y")}"
      registration.update!(amount_paise: registration.batch.fees_paise, notes: [ registration.notes.presence, note ].compact.join("\n"))
      redirect_to admin_registration_path(registration), notice: "Balance marked as received."
    else
      redirect_to admin_registration_path(registration), alert: "Nothing to mark - no balance due on a paid registration."
    end
  end

  # The physical class list — paid seats only, grouped for a printed
  # sheet rather than sorted by signup date.
  def roster
    @batch = Batch.active.first
    @registrations = @batch ? @batch.registrations.paid.order(:preferred_slot, :name) : Registration.none
  end

  def export
    registrations = Registration.includes(:batch).order(created_at: :desc)
    csv = CSV.generate do |rows|
      rows << [ "Name", "Phone", "Email", "City", "Slot", "Experience", "Status", "Paid at",
                "Receipt", "Amount paid (₹)", "Balance due (₹)", "Notes" ]
      registrations.each do |r|
        rows << [ r.name, r.phone, r.email, r.city, r.preferred_slot, r.experience_level, r.status,
                  r.paid_at, r.receipt, r.amount_paise / 100.0, r.balance_due_paise / 100.0, r.notes ]
      end
    end
    send_data csv, filename: "registrations-#{Date.current}.csv"
  end

  private

  def registration_params
    attrs = params.require(:registration).permit(
      :name, :phone, :email, :city, :experience_level, :preferred_slot,
      :status, :notes, :amount_rupees
    )
    if attrs[:amount_rupees].present?
      attrs[:amount_paise] = (attrs.delete(:amount_rupees).to_f * 100).round
    else
      attrs.delete(:amount_rupees)
    end
    attrs
  end
end
