require "csv"

class Admin::BatchesController < Admin::BaseController
  before_action :set_batch, only: %i[show edit update activate deactivate export]

  def index
    @batches = Batch.order(starts_on: :desc, id: :desc)
  end

  # The batch report: who paid, how much, what's still due.
  def show
    @registrations = @batch.registrations.paid.order(:name)
  end

  def new
    latest = Batch.order(:id).last
    @batch = Batch.new(
      name: "Batch #{Batch.count + 1}", duration_months: latest&.duration_months || 3, seat_limit: latest&.seat_limit || 50,
      fees_paise: latest&.fees_paise || 1_000_000, booking_paise: latest&.booking_paise || 200_000
    )
  end

  # New batches start hidden, so the current batch keeps taking
  # registrations until the owner switches over on purpose.
  def create
    @batch = Batch.new(batch_params.merge(active: false))
    if @batch.save
      redirect_to admin_batches_path, notice: "#{@batch.name} created. Use 'Make active' when it should start taking registrations."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  # fees/booking come in as rupees from the form and are stored as paise.
  def update
    if @batch.update(batch_params)
      redirect_to admin_batches_path, notice: "#{@batch.name} updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def activate
    @batch.activate!
    redirect_to admin_batches_path, notice: "#{@batch.name} is now open for registration; other batches are closed."
  end

  def deactivate
    @batch.update!(active: false)
    redirect_to admin_batches_path, notice: "#{@batch.name} closed. Registration is off until a batch is made active."
  end

  def export
    csv = CSV.generate do |rows|
      rows << [ "Name", "Phone", "Email", "City", "Slot", "Status", "Batch fee (₹)", "Paid (₹)", "Balance due (₹)",
                "Paid at", "Receipt", "Notes" ]
      @batch.registrations.order(:name).each do |r|
        rows << [ r.name, r.phone, r.email, r.city, r.preferred_slot, r.status, @batch.fees_paise / 100.0,
                  r.paid? ? r.amount_paise / 100.0 : 0, r.paid? ? [ r.balance_due_paise, 0 ].max / 100.0 : nil,
                  r.paid_at, r.receipt, r.notes ]
      end
    end
    send_data csv, filename: "#{@batch.name.parameterize}-registrations-#{Date.current}.csv"
  end

  private

  def set_batch
    @batch = Batch.find(params[:id])
  end

  def batch_params
    attrs = params.require(:batch).permit(:name, :starts_on, :duration_months, :seat_limit, :fees_rupees, :booking_rupees)
    attrs[:fees_paise] = (attrs.delete(:fees_rupees).to_s.delete(",").to_f * 100).round if attrs.key?(:fees_rupees)
    attrs[:booking_paise] = (attrs.delete(:booking_rupees).to_s.delete(",").to_f * 100).round if attrs.key?(:booking_rupees)
    attrs
  end
end
