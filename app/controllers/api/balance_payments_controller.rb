class Api::BalancePaymentsController < Api::BaseController
  rate_limit to: 30, within: 5.minutes, only: :lookup,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }
  rate_limit to: 20, within: 5.minutes, only: :create,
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
  # from the request, same rule as the registration payment. Uses a
  # Payment Link (see RazorpayPaymentLink) instead of the embedded
  # checkout widget - a plain redirect, not an iframe/popup, so it isn't
  # exposed to the WebView/Safari activation bugs that widget had.
  def create
    registration = Registration.paid.find_by(id: params[:registration_id], phone: params[:phone].to_s.gsub(/\D/, ""))
    return render json: { error: "registration not found" }, status: :not_found unless registration

    due = registration.balance_due_paise
    return render json: { error: "nothing due" }, status: :unprocessable_entity unless due > 0

    amount = params[:option] == "installment" ? registration.installment_paise : due
    return render json: { error: "that option isn't available" }, status: :unprocessable_entity unless amount

    payment = registration.balance_payments.create!(amount_paise: amount)
    link = RazorpayPaymentLink.create(
      amount: amount,
      description: "Course fee — balance payment",
      reference_id: "#{registration.receipt}-B#{payment.id}",
      callback_url: balance_payment_callback_url(payment),
      name: registration.name,
      phone: registration.phone
    )
    payment.update!(razorpay_payment_link_id: link["id"])

    render json: { id: payment.id, short_url: link["short_url"] }
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] balance payment link create failed: #{e.class} #{e.message}")
    render json: { error: "could not start payment, please try again" }, status: :bad_gateway
  end

  private

  def short_name(name)
    first, *rest = name.to_s.split
    rest.empty? ? first : "#{first} #{rest.last[0]}."
  end
end
