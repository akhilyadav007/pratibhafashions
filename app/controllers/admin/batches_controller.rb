require "csv"

class Admin::BatchesController < Admin::BaseController
  before_action :set_batch, only: %i[show edit update activate deactivate export]

  def index
    @batches = Batch.order(starts_on: :desc, id: :desc)
  end

  # The batch report: who paid, how much, what's still due.
  def show
    @students = student_rows(@batch)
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
    redirect_to admin_batches_path, notice: "#{@batch.name} is now open for registration. Other open batches stay open."
  end

  def deactivate
    @batch.deactivate!
    remaining = Batch.active.count
    message = remaining.zero? ? "#{@batch.name} closed. No batch is open now, so registration is off." : "#{@batch.name} closed. #{remaining} #{"batch".pluralize(remaining)} still open."
    redirect_to admin_batches_path, notice: message
  end

  # One row per student (phone number), so totals add up: the same
  # number paying twice is one line with the combined amount.
  def export
    csv = CSV.generate do |rows|
      rows << [ "Name", "Phone", "Email", "City", "Slot", "Batch fee (₹)", "Total paid (₹)", "Balance due (₹)",
                "Receipts", "Last paid", "Notes" ]
      student_rows(@batch).each do |st|
        rows << [ st[:name], st[:phone], st[:email], st[:city], st[:slot], @batch.fees_paise / 100.0,
                  st[:paid_paise] / 100.0, st[:due_paise] / 100.0, st[:receipts].join(" "), st[:last_paid_at], st[:notes] ]
      end
    end
    send_data csv, filename: "#{@batch.name.parameterize}-students-#{Date.current}.csv"
  end

  private

  def student_rows(batch)
    batch.registrations.paid.order(:created_at).group_by(&:phone).map do |phone, rows|
      paid = rows.sum(&:amount_paise)
      {
        name: rows.first.name, phone: phone, email: rows.map(&:email).compact_blank.last, city: rows.first.city,
        slot: rows.last.preferred_slot, paid_paise: paid, due_paise: [ batch.fees_paise - paid, 0 ].max,
        receipts: rows.map(&:receipt), last_paid_at: rows.map(&:paid_at).compact.max,
        notes: rows.map(&:notes).compact_blank.join(" | "), registration_id: rows.first.id
      }
    end.sort_by { |st| st[:name].downcase }
  end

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
