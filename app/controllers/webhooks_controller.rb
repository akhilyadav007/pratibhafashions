# Not a subclass of ApplicationController — see Api::BaseController's
# comment. Razorpay's webhook is a server-to-server POST; it should
# never be subject to browser-version gating or CSRF.
class WebhooksController < ActionController::Base
  skip_forgery_protection

  # The browser's own verify call can be lost to a dropped connection.
  # This is what stops a paid student having no seat. Razorpay retries
  # delivery, so this must be safe to run more than once for the same
  # payment — mark_paid! (shared with Api::RegistrationsController) is
  # a no-op if the registration is already paid.
  def razorpay
    body = request.raw_post
    secret = Rails.application.credentials.dig(:razorpay, :webhook_secret)

    begin
      Razorpay::Utility.verify_webhook_signature(body, request.headers["X-Razorpay-Signature"], secret)
    rescue SecurityError
      return head :bad_request
    end

    event = JSON.parse(body)
    if event["event"] == "payment.captured"
      payment = event.dig("payload", "payment", "entity")
      registration = Registration.find_by(razorpay_order_id: payment["order_id"])
      if registration
        registration.mark_paid!(payment["id"])
      else
        BalancePayment.find_by(razorpay_order_id: payment["order_id"])&.mark_paid!(payment["id"])
      end
    end

    head :ok # always 200, or Razorpay keeps retrying
  rescue JSON::ParserError
    head :bad_request
  end
end
