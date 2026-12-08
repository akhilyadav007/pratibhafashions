# Where Razorpay lands the browser after a Payment Link payment (see
# RazorpayPaymentLink#create's callback_url / callback_method: "get").
# Payment Links replaced the embedded Checkout widget used earlier this
# project: that widget opened an in-page iframe/popup which failed for
# some users no matter how it was tuned (WebView sandboxing, Safari
# expiring "user activation" across an async gap before it could open).
# A Payment Link is just a plain URL on Razorpay's own domain - the
# browser navigates there and back like any other link, so there's no
# popup or iframe left for any of that to break.
#
# Not a subclass of ApplicationController and not gated by
# enforce_site_status — same reasoning as WebhooksController. This is a
# real payment Razorpay already captured; it must be recorded no matter
# what the site's maintenance/lock switches are set to, and the request
# here comes from Razorpay's own redirect, not a same-origin form.
class PaymentCallbacksController < ActionController::Base
  skip_forgery_protection

  def registration
    registration = Registration.find(params[:id])
    if params[:razorpay_payment_id].present?
      RazorpayPaymentVerification.call(
        registration,
        payment_link_id: params[:razorpay_payment_link_id],
        reference_id: params[:razorpay_payment_link_reference_id],
        status: params[:razorpay_payment_link_status],
        payment_id: params[:razorpay_payment_id],
        signature: params[:razorpay_signature]
      )
      redirect_to course_path(paid_receipt: registration.receipt, anchor: "register")
    else
      redirect_to course_path(payment_failed: 1, anchor: "register")
    end
  rescue ActiveRecord::RecordNotFound, RazorpayPaymentVerification::Failed, Razorpay::Error => e
    Rails.logger.error("[Razorpay] registration callback failed: #{e.class} #{e.message}")
    redirect_to course_path(payment_failed: 1, anchor: "register")
  end

  def staff_application
    application = StaffApplication.find(params[:id])
    if params[:razorpay_payment_id].present?
      RazorpayPaymentVerification.call(
        application,
        payment_link_id: params[:razorpay_payment_link_id],
        reference_id: params[:razorpay_payment_link_reference_id],
        status: params[:razorpay_payment_link_status],
        payment_id: params[:razorpay_payment_id],
        signature: params[:razorpay_signature]
      )
      redirect_to careers_thanks_path(receipt: application.receipt)
    else
      redirect_to careers_pay_path(application.receipt, payment_failed: 1)
    end
  rescue ActiveRecord::RecordNotFound
    redirect_to careers_path
  rescue RazorpayPaymentVerification::Failed, Razorpay::Error => e
    Rails.logger.error("[Razorpay] staff fee callback failed: #{e.class} #{e.message}")
    redirect_to careers_pay_path(application.receipt, payment_failed: 1)
  end

  def balance
    payment = BalancePayment.find(params[:id])
    if params[:razorpay_payment_id].present?
      RazorpayPaymentVerification.call(
        payment,
        payment_link_id: params[:razorpay_payment_link_id],
        reference_id: params[:razorpay_payment_link_reference_id],
        status: params[:razorpay_payment_link_status],
        payment_id: params[:razorpay_payment_id],
        signature: params[:razorpay_signature]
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
