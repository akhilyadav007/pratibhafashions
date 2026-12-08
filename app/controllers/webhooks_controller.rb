# Not a subclass of ApplicationController — see Api::BaseController's
# comment. Razorpay's webhook is a server-to-server POST; it should
# never be subject to browser-version gating or CSRF.
class WebhooksController < ActionController::Base
  skip_forgery_protection

  # The browser's own callback redirect can be lost to a dropped
  # connection. This is what stops a paid student having no seat.
  # Razorpay retries delivery, so this must be safe to run more than
  # once for the same payment — mark_paid! (shared with the API
  # controllers) is a no-op if the registration/payment is already
  # paid. payment_link.paid is the event for Payment Links (what
  # RazorpayPaymentLink creates) — its payload carries both the
  # payment_link and payment entities together, so the payment_link_id
  # we stored at creation time is enough to find our row.
  def razorpay
    body = request.raw_post
    secret = Rails.application.credentials.dig(:razorpay, :webhook_secret)

    begin
      Razorpay::Utility.verify_webhook_signature(body, request.headers["X-Razorpay-Signature"], secret)
    rescue SecurityError
      return head :bad_request
    end

    event = JSON.parse(body)
    if event["event"] == "payment_link.paid"
      payment_link_id = event.dig("payload", "payment_link", "entity", "id")
      payment = event.dig("payload", "payment", "entity")
      payable = Registration.find_by(razorpay_payment_link_id: payment_link_id) ||
                BalancePayment.find_by(razorpay_payment_link_id: payment_link_id) ||
                StaffApplication.find_by(razorpay_payment_link_id: payment_link_id)
      payable&.mark_paid!(payment["id"])
    end

    head :ok # always 200, or Razorpay keeps retrying
  rescue JSON::ParserError
    head :bad_request
  end
end
