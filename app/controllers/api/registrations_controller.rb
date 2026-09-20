class Api::RegistrationsController < Api::BaseController
  rate_limit to: 20, within: 5.minutes, only: :create,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }
  rate_limit to: 20, within: 5.minutes, only: :verify,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }

  # Creates the registration row and the Razorpay order together. The
  # amount is never read from the request — it comes from the active
  # batch's booking_paise, so a tampered client can't pay ₹1 and book
  # a seat. If the batch is full, no order is created at all.
  def create
    batch = Batch.active.first
    return render json: { error: "registration is not open right now" }, status: :unprocessable_entity unless batch
    return render json: { error: "batch full" }, status: :gone if batch.full?

    registration = batch.registrations.new(
      registration_params.merge(amount_paise: batch.booking_paise, receipt: Registration.generate_receipt)
    )

    unless registration.save
      return render json: { error: registration.errors.full_messages }, status: :unprocessable_entity
    end

    order = Razorpay::Order.create(
      amount: registration.amount_paise,
      currency: "INR",
      receipt: registration.receipt,
      notes: { name: registration.name, phone: registration.phone, slot: registration.preferred_slot }
    )
    registration.update!(razorpay_order_id: order.id)

    render json: {
      id: registration.id,
      order_id: order.id,
      amount: registration.amount_paise,
      key_id: Rails.application.credentials.dig(:razorpay, :key_id),
      callback_url: registration_payment_callback_url(registration)
    }
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] order create failed: #{e.class} #{e.message}")
    render json: { error: "could not start payment, please try again" }, status: :bad_gateway
  end

  # Verifies the signature using the order_id from OUR database — never
  # the one the browser sends back — then re-confirms with Razorpay
  # directly (captured status + amount match) before marking paid.
  # A forged signature is rejected, not retried.
  def verify
    registration = Registration.find(params[:id])
    RazorpayPaymentVerification.call(
      registration, order_id: registration.razorpay_order_id,
      payment_id: params.require(:razorpay_payment_id), signature: params.require(:razorpay_signature)
    )
    render json: { receipt: registration.receipt }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "registration not found" }, status: :not_found
  rescue RazorpayPaymentVerification::Failed => e
    render json: { error: e.message }, status: :bad_request
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] payment fetch failed: #{e.class} #{e.message}")
    render json: { error: "verification failed" }, status: :bad_gateway
  end

  private

  def registration_params
    params.permit(:name, :phone, :city, :email, :experience_level, :preferred_slot)
  end
end
