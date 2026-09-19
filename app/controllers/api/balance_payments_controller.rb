class Api::BalancePaymentsController < Api::BaseController
  rate_limit to: 30, within: 5.minutes, only: :lookup,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }
  rate_limit to: 20, within: 5.minutes, only: [ :create, :verify ],
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }

  # What does this phone still owe? Shows only a shortened name, and the
  # amounts - enough to pay, not enough to learn much about anyone.
  def lookup
    phone = params[:phone].to_s.gsub(/\D/, "")
    # One entry per batch even if the phone has several rows in it - the
    # balance is combined across them, so pick the latest to pay against.
    owing = Registration.paid.where(phone: phone).includes(:batch, :balance_payments)
                        .group_by(&:batch_id).values.map { |rows| rows.max_by(&:id) }
                        .select { |r| r.balance_due_paise > 0 }

    render json: {
      registrations: owing.map do |r|
        {
          id: r.id,
          name: short_name(r.name),
          batch: r.batch.name,
          balance_due_rupees: r.balance_due_paise / 100,
          installment_rupees: r.installment_paise && r.installment_paise / 100
        }
      end
    }
  end

  # The amount is decided here from what's actually owed - never read
  # from the request, same rule as the registration payment.
  def create
    registration = Registration.paid.find_by(id: params[:registration_id], phone: params[:phone].to_s.gsub(/\D/, ""))
    return render json: { error: "registration not found" }, status: :not_found unless registration

    due = registration.balance_due_paise
    return render json: { error: "nothing due" }, status: :unprocessable_entity unless due > 0

    amount = params[:option] == "installment" ? registration.installment_paise : due
    return render json: { error: "that option isn't available" }, status: :unprocessable_entity unless amount

    payment = registration.balance_payments.create!(amount_paise: amount)
    order = Razorpay::Order.create(
      amount: amount,
      currency: "INR",
      receipt: "#{registration.receipt}-B#{payment.id}",
      notes: { name: registration.name, phone: registration.phone, kind: "balance" }
    )
    payment.update!(razorpay_order_id: order.id)

    render json: {
      id: payment.id,
      order_id: order.id,
      amount: amount,
      key_id: Rails.application.credentials.dig(:razorpay, :key_id)
    }
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] balance order create failed: #{e.class} #{e.message}")
    render json: { error: "could not start payment, please try again" }, status: :bad_gateway
  end

  def verify
    payment = BalancePayment.find(params[:id])

    begin
      Razorpay::Utility.verify_payment_signature(
        razorpay_order_id: payment.razorpay_order_id,
        razorpay_payment_id: params.require(:razorpay_payment_id),
        razorpay_signature: params.require(:razorpay_signature)
      )
    rescue SecurityError
      payment.update!(status: "failed") unless payment.paid?
      return render json: { error: "signature mismatch" }, status: :bad_request
    end

    razorpay_payment = Razorpay::Payment.fetch(params[:razorpay_payment_id])
    unless razorpay_payment.status == "captured" && razorpay_payment.amount == payment.amount_paise
      return render json: { error: "payment not captured" }, status: :bad_request
    end

    payment.mark_paid!(razorpay_payment.id)
    registration = payment.registration.reload
    render json: {
      receipt: registration.receipt,
      paid_rupees: payment.amount_paise / 100,
      balance_due_rupees: [ registration.balance_due_paise, 0 ].max / 100
    }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "payment not found" }, status: :not_found
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] balance payment fetch failed: #{e.class} #{e.message}")
    render json: { error: "verification failed" }, status: :bad_gateway
  end

  private

  def short_name(name)
    first, *rest = name.to_s.split
    rest.empty? ? first : "#{first} #{rest.last[0]}."
  end
end
