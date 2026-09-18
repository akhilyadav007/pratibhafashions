class Admin::BatchesController < Admin::BaseController
  before_action :set_batch

  def edit
  end

  # fees/booking come in as rupees from the form and get stored as
  # paise, same pattern as admin/registrations' amount_rupees field.
  def update
    if @batch.update(batch_params)
      redirect_to admin_root_path, notice: "Batch updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_batch
    @batch = Batch.active.first
    redirect_to admin_root_path, alert: "No active batch to edit." unless @batch
  end

  def batch_params
    attrs = params.require(:batch).permit(:name, :starts_on, :seat_limit, :fees_rupees, :booking_rupees)
    attrs[:fees_paise] = (attrs.delete(:fees_rupees).to_f * 100).round if attrs[:fees_rupees]
    attrs[:booking_paise] = (attrs.delete(:booking_rupees).to_f * 100).round if attrs[:booking_rupees]
    attrs
  end
end
