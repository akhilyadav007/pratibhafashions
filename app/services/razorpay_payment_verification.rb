# Verifies a completed Payment Link payment - shared by the browser
# callback redirect (PaymentCallbacksController) and can be reused by a
# webhook handler. Both paths receive the same four fields plus a
# signature; Razorpay's documented formula is
# payment_link_id|payment_link_reference_id|payment_link_status|payment_id.
class RazorpayPaymentVerification
  Failed = Class.new(StandardError)

  def self.call(payable, payment_link_id:, reference_id:, status:, payment_id:, signature:)
    begin
      Razorpay::Utility.verify_payment_link_signature(
        payment_link_id: payment_link_id,
        payment_link_reference_id: reference_id,
        payment_link_status: status,
        razorpay_payment_id: payment_id,
        razorpay_signature: signature
      )
    rescue SecurityError
      if payable.respond_to?(:mark_payment_failed!)
        payable.mark_payment_failed!
      else
        payable.update!(status: "failed") unless payable.paid?
      end
      raise Failed, "signature mismatch"
    end

    raise Failed, "payment link not paid" unless status == "paid"

    payment = Razorpay::Payment.fetch(payment_id)
    unless payment.status == "captured" && payment.amount == payable.amount_paise
      raise Failed, "payment not captured"
    end

    payable.mark_paid!(payment.id)
    payment
  end
end
