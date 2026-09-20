require "test_helper"
require "ostruct"

class RazorpayPaymentVerificationTest < ActiveSupport::TestCase
  test "marks paid on a valid, paid-status, captured, amount-matched signature" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_svc1")

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_svc1", status: "captured", amount: registration.amount_paise) do
        RazorpayPaymentVerification.call(
          registration, payment_link_id: "plink_svc1", reference_id: registration.receipt,
          status: "paid", payment_id: "pay_svc1", signature: "sig"
        )
      end
    end

    assert registration.reload.paid?
  end

  test "raises Failed and marks failed on a forged signature" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_svc2")

    Razorpay::Utility.stub :verify_payment_link_signature, ->(*) { raise SecurityError } do
      assert_raises(RazorpayPaymentVerification::Failed) do
        RazorpayPaymentVerification.call(
          registration, payment_link_id: "plink_svc2", reference_id: registration.receipt,
          status: "paid", payment_id: "pay_fake", signature: "forged"
        )
      end
    end

    assert registration.reload.failed?
  end

  test "raises Failed without touching status when the amount doesn't match" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_svc3")

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_svc3", status: "captured", amount: 1) do
        assert_raises(RazorpayPaymentVerification::Failed) do
          RazorpayPaymentVerification.call(
            registration, payment_link_id: "plink_svc3", reference_id: registration.receipt,
            status: "paid", payment_id: "pay_svc3", signature: "sig"
          )
        end
      end
    end

    assert registration.reload.pending?
  end

  test "raises Failed when the payment link status isn't paid (e.g. partially_paid)" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_svc4")

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      assert_raises(RazorpayPaymentVerification::Failed) do
        RazorpayPaymentVerification.call(
          registration, payment_link_id: "plink_svc4", reference_id: registration.receipt,
          status: "partially_paid", payment_id: "pay_svc4", signature: "sig"
        )
      end
    end

    assert registration.reload.pending?
  end
end
