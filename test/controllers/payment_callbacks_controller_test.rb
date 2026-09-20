require "test_helper"
require "ostruct"

class PaymentCallbacksControllerTest < ActionDispatch::IntegrationTest
  test "a successful registration callback marks it paid and redirects with the receipt" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_cb1")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb1", status: "captured", amount: registration.amount_paise) do
        post registration_payment_callback_path(registration), params: {
          razorpay_order_id: "order_cb1", razorpay_payment_id: "pay_cb1", razorpay_signature: "sig"
        }
      end
    end

    assert_redirected_to "#{root_path}?paid_receipt=#{registration.receipt}#register"
    assert registration.reload.paid?
  end

  test "a failed/cancelled registration payment (no razorpay_payment_id) redirects without marking paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_cb2")

    post registration_payment_callback_path(registration), params: {
      "error[code]" => "PAYMENT_CANCELLED", "error[description]" => "cancelled by user"
    }

    assert_redirected_to "#{root_path}?payment_failed=1#register"
    assert_not registration.reload.paid?
  end

  test "a forged signature on the callback does not mark paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_cb3")

    Razorpay::Utility.stub :verify_payment_signature, ->(*) { raise SecurityError } do
      post registration_payment_callback_path(registration), params: {
        razorpay_order_id: "order_cb3", razorpay_payment_id: "pay_fake", razorpay_signature: "forged"
      }
    end

    assert_redirected_to "#{root_path}?payment_failed=1#register"
    assert registration.reload.failed?
  end

  test "an unknown registration id redirects to payment_failed instead of erroring" do
    post registration_payment_callback_path(999_999_999), params: { razorpay_payment_id: "pay_x" }
    assert_redirected_to "#{root_path}?payment_failed=1#register"
  end

  test "THE CRITICAL CASE: a payment is still recorded even while the site is in maintenance mode or locked" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_cb4")
    SiteSetting.current.update!(maintenance_mode: true, hosting_expired: true)

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb4", status: "captured", amount: registration.amount_paise) do
        post registration_payment_callback_path(registration), params: {
          razorpay_order_id: "order_cb4", razorpay_payment_id: "pay_cb4", razorpay_signature: "sig"
        }
      end
    end

    assert registration.reload.paid?, "a real captured payment must be recorded no matter what the site switches are set to"
  end

  test "a successful balance callback credits the registration and redirects to pay-balance" do
    registration = registrations(:paid_one)
    payment = registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_cb5")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb5", status: "captured", amount: 400_000) do
        post balance_payment_callback_path(payment), params: {
          razorpay_order_id: "order_cb5", razorpay_payment_id: "pay_cb5", razorpay_signature: "sig"
        }
      end
    end

    assert_redirected_to pay_balance_path(paid_receipt: registration.receipt)
    assert payment.reload.paid?
    assert_equal 600_000, registration.reload.amount_paise
  end

  test "a failed balance callback redirects to pay-balance with payment_failed and credits nothing" do
    registration = registrations(:paid_one)
    payment = registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_cb6")

    post balance_payment_callback_path(payment), params: { "error[code]" => "PAYMENT_CANCELLED" }

    assert_redirected_to pay_balance_path(payment_failed: 1)
    assert_not payment.reload.paid?
    assert_equal 200_000, registration.reload.amount_paise
  end
end
