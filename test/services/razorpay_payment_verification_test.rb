require "test_helper"
require "ostruct"

class RazorpayPaymentVerificationTest < ActiveSupport::TestCase
  test "marks paid on a valid, captured, amount-matched signature" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_svc1")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_svc1", status: "captured", amount: registration.amount_paise) do
        RazorpayPaymentVerification.call(registration, order_id: "order_svc1", payment_id: "pay_svc1", signature: "sig")
      end
    end

    assert registration.reload.paid?
  end

  test "raises Failed and marks failed on a forged signature" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_svc2")

    Razorpay::Utility.stub :verify_payment_signature, ->(*) { raise SecurityError } do
      assert_raises(RazorpayPaymentVerification::Failed) do
        RazorpayPaymentVerification.call(registration, order_id: "order_svc2", payment_id: "pay_fake", signature: "forged")
      end
    end

    assert registration.reload.failed?
  end

  test "raises Failed without touching status when the amount doesn't match" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_svc3")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_svc3", status: "captured", amount: 1) do
        assert_raises(RazorpayPaymentVerification::Failed) do
          RazorpayPaymentVerification.call(registration, order_id: "order_svc3", payment_id: "pay_svc3", signature: "sig")
        end
      end
    end

    assert registration.reload.pending?
  end
end
