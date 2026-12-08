class Api::RegistrationsController < Api::BaseController
  rate_limit to: 20, within: 5.minutes, only: :create,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }

  # Creates the registration row and a Razorpay Payment Link together. The
  # amount is never read from the request — it comes from the active
  # batch's booking_paise, so a tampered client can't pay ₹1 and book
  # a seat. If the batch is full, no payment link is created at all.
  #
  # Payment Links replace the embedded Razorpay Checkout widget used
  # earlier: the client just navigates to short_url (a plain top-level
  # redirect, same as clicking any other link) instead of opening an
  # in-page iframe/popup. That sidesteps an entire class of bugs this
  # embedded widget had - iframe sandboxing in some in-app browsers,
  # and Safari expiring "user activation" across the fetch that used to
  # happen before rzp.open() - since there's no popup or iframe left to
  # fail in the first place.
  def create
    batch = chosen_batch
    return render json: { error: "please choose a batch" }, status: :unprocessable_entity if batch == :ambiguous
    return render json: { error: "registration is not open right now" }, status: :unprocessable_entity unless batch
    return render json: { error: "batch full" }, status: :gone if batch.full?

    registration = batch.registrations.new(
      registration_params.merge(amount_paise: batch.booking_paise, receipt: Registration.generate_receipt)
    )

    unless registration.save
      return render json: { error: registration.errors.full_messages }, status: :unprocessable_entity
    end

    link = RazorpayPaymentLink.create(
      amount: registration.amount_paise,
      description: "Course registration amount: #{batch.name}",
      reference_id: registration.receipt,
      callback_url: registration_payment_callback_url(registration),
      name: registration.name,
      phone: registration.phone
    )
    registration.update!(razorpay_payment_link_id: link["id"])

    render json: { id: registration.id, short_url: link["short_url"] }
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] payment link create failed: #{e.class} #{e.message}")
    render json: { error: "could not start payment, please try again" }, status: :bad_gateway
  end

  private

  # The batch the visitor picked, which must be open. Several batches can
  # be open at once; a request without batch_id (a page loaded before this
  # change) still works when exactly one batch is open.
  def chosen_batch
    open = Batch.open_for_registration
    return open.find_by(id: params[:batch_id]) if params[:batch_id].present?

    open.one? ? open.first : (open.exists? ? :ambiguous : nil)
  end

  def registration_params
    params.permit(:name, :phone, :city, :email, :experience_level, :preferred_slot)
    # batch_id is read separately (chosen_batch), never mass-assigned.
  end
end
