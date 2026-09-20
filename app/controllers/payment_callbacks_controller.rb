# Where Razorpay lands the browser after a redirect-mode checkout (see
# openCheckout() in registration_controller.js / balance_controller.js —
# redirect: true is used everywhere now, since the in-page iframe/popup
# checkout fails on some devices: Razorpay's own script creates an
# iframe and shows "This browser is not supported" if that iframe never
# gets a window, which happens behind some ad-blockers, content filters
# and, going by field reports, some iOS browsers. A full-page trip to
# Razorpay's own site and back avoids the iframe entirely.
#
# Not a subclass of ApplicationController and not gated by
# enforce_site_status — same reasoning as WebhooksController. This is a
# real payment Razorpay already captured; it must be recorded no matter
# what the site's maintenance/lock switches are set to, and the POST
# here comes from Razorpay's own redirect, not a same-origin form.
class PaymentCallbacksController < ActionController::Base
  skip_forgery_protection

  def registration
    registration = Registration.find(params[:id])
    if params[:razorpay_payment_id].present?
      RazorpayPaymentVerification.call(
        registration, order_id: params[:razorpay_order_id],
        payment_id: params[:razorpay_payment_id], signature: params[:razorpay_signature]
      )
      redirect_to root_path(paid_receipt: registration.receipt, anchor: "register")
    else
      redirect_to root_path(payment_failed: 1, anchor: "register")
    end
  rescue ActiveRecord::RecordNotFound, RazorpayPaymentVerification::Failed, Razorpay::Error => e
    Rails.logger.error("[Razorpay] registration callback failed: #{e.class} #{e.message}")
    redirect_to root_path(payment_failed: 1, anchor: "register")
  end

  def balance
    payment = BalancePayment.find(params[:id])
    if params[:razorpay_payment_id].present?
      RazorpayPaymentVerification.call(
        payment, order_id: params[:razorpay_order_id],
        payment_id: params[:razorpay_payment_id], signature: params[:razorpay_signature]
      )
      redirect_to pay_balance_path(paid_receipt: payment.registration.receipt)
    else
      redirect_to pay_balance_path(payment_failed: 1)
    end
  rescue ActiveRecord::RecordNotFound, RazorpayPaymentVerification::Failed, Razorpay::Error => e
    Rails.logger.error("[Razorpay] balance callback failed: #{e.class} #{e.message}")
    redirect_to pay_balance_path(payment_failed: 1)
  end
end
