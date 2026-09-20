# Shared by both payment flows (the in-page popup's XHR verify call, and
# the redirect flow's server-side callback): verifies a Razorpay payment
# against a record that responds to amount_paise/paid?/update!(status:)/
# mark_paid! — Registration and BalancePayment both already do.
class RazorpayPaymentVerification
  Failed = Class.new(StandardError)

  def self.call(payable, order_id:, payment_id:, signature:)
    begin
      Razorpay::Utility.verify_payment_signature(
        razorpay_order_id: order_id, razorpay_payment_id: payment_id, razorpay_signature: signature
      )
    rescue SecurityError
      payable.update!(status: "failed") unless payable.paid?
      raise Failed, "signature mismatch"
    end

    payment = Razorpay::Payment.fetch(payment_id)
    unless payment.status == "captured" && payment.amount == payable.amount_paise
      raise Failed, "payment not captured"
    end

    payable.mark_paid!(payment.id)
    payment
  end
end
