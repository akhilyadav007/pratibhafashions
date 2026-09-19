class Api::RegistrationsController < Api::BaseController
  rate_limit to: 20, within: 5.minutes, only: :create,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }
  rate_limit to: 20, within: 5.minutes, only: :verify,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }
  rate_limit to: 30, within: 5.minutes, only: :check_phone,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }

  # Early, non-committal check so step 1 can warn before the student
  # reaches payment. Not the real enforcement — Registration's own
  # create-time validation is what actually stops a duplicate; this is
  # just so the warning shows up at a sane point in the form instead of
  # after clicking Pay.
  def check_phone
    phone = params[:phone].to_s.gsub(/\D/, "")
    batch = Batch.active.first
    already_paid = batch.present? && batch.registrations.paid.exists?(phone: phone)
    due_paise = Registration.outstanding_balance_paise(phone)
    render json: { already_registered: already_paid, balance_due_rupees: due_paise / 100 }
  end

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
      key_id: Rails.application.credentials.dig(:razorpay, :key_id)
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

    begin
      Razorpay::Utility.verify_payment_signature(
        razorpay_order_id: registration.razorpay_order_id,
        razorpay_payment_id: params.require(:razorpay_payment_id),
        razorpay_signature: params.require(:razorpay_signature)
      )
    rescue SecurityError
      registration.update!(status: "failed")
      return render json: { error: "signature mismatch" }, status: :bad_request
    end

    payment = Razorpay::Payment.fetch(params[:razorpay_payment_id])
    unless payment.status == "captured" && payment.amount == registration.amount_paise
      return render json: { error: "payment not captured" }, status: :bad_request
    end

    registration.mark_paid!(payment.id)

    render json: { receipt: registration.receipt }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "registration not found" }, status: :not_found
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] payment fetch failed: #{e.class} #{e.message}")
    render json: { error: "verification failed" }, status: :bad_gateway
  end

  private

  def registration_params
    params.permit(:name, :phone, :city, :email, :experience_level, :preferred_slot)
  end
end
