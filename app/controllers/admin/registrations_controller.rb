require "csv"

class Admin::RegistrationsController < Admin::BaseController
  PER_PAGE = 50

  def index
    scope = Registration.includes(:batch)
    scope = scope.where("name ILIKE :q OR phone ILIKE :q", q: "%#{params[:q]}%") if params[:q].present?
    scope = scope.where(batch_id: params[:batch_id]) if params[:batch_id].present?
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
    batch = Batch.find_by(id: params.dig(:registration, :batch_id)) || Batch.featured
    unless batch
      return redirect_to new_admin_registration_path, alert: "No batch to add this to — create one first."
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

  # Balance is often collected offline (cash, UPI to her phone, ...), so
  # she records whatever amount actually came in. Amounts add up; once the
  # total reaches the batch fee the phone is free to register again.
  def record_payment
    registration = Registration.find(params[:id])
    amount = (params[:amount_rupees].to_s.delete(",").to_f * 100).round
    due = registration.balance_due_paise

    if !registration.paid? || due <= 0
      return redirect_to admin_registration_path(registration), alert: "Nothing to record - no balance due on a paid registration."
    elsif amount <= 0
      return redirect_to admin_registration_path(registration), alert: "Enter an amount greater than 0."
    elsif amount > due
      return redirect_to admin_registration_path(registration), alert: "That's more than the ₹#{helpers.number_with_delimiter(due / 100)} balance due."
    end

    line = "₹#{helpers.number_with_delimiter(amount / 100)} received offline on #{Time.current.strftime("%d %b %Y")}"
    line += " — #{params[:note].to_s.strip.first(200)}" if params[:note].present?
    registration.update!(amount_paise: registration.amount_paise + amount,
                         notes: [ registration.notes.presence, line ].compact.join("\n"))

    remaining = registration.balance_due_paise
    notice = remaining > 0 ? "Recorded. ₹#{helpers.number_with_delimiter(remaining / 100)} still due." : "Recorded. Balance cleared."
    redirect_to admin_registration_path(registration), notice: notice
  end

  # The physical class list — paid seats only, grouped for a printed
  # sheet rather than sorted by signup date.
  def roster
    @batches = Batch.order(starts_on: :desc).to_a
    @batch = Batch.find_by(id: params[:batch_id]) || Batch.featured || @batches.first
    @registrations = @batch ? @batch.registrations.paid.order(:preferred_slot, :name).to_a.uniq(&:phone) : []
  end

  def export
    registrations = Registration.includes(:batch).order(created_at: :desc)
    send_data registrations_csv(registrations), filename: "registrations-#{Date.current}.csv"
  end

  # One student's history across every batch - matched by phone number,
  # since that's what identifies a person here.
  def student_export
    registration = Registration.find(params[:id])
    registrations = Registration.includes(:batch).where(phone: registration.phone).order(:created_at)
    send_data registrations_csv(registrations), filename: "student-#{registration.phone}-#{Date.current}.csv"
  end

  private

  def registrations_csv(registrations)
    CSV.generate do |rows|
      rows << [ "Batch", "Name", "Phone", "Email", "City", "Slot", "Experience", "Status", "Paid at",
                "Receipt", "Batch fee (₹)", "Paid on this row (₹)", "Batch balance due (₹, same on every row of a batch)", "Notes" ]
      registrations.each do |r|
        rows << [ r.batch.name, r.name, r.phone, r.email, r.city, r.preferred_slot, r.experience_level, r.status,
                  r.paid_at, r.receipt, r.batch.fees_paise / 100.0,
                  r.paid? ? r.amount_paise / 100.0 : 0, r.paid? ? [ r.balance_due_paise, 0 ].max / 100.0 : nil, r.notes ]
      end
    end
  end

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
