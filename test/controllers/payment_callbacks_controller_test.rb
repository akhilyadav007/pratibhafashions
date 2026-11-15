require "test_helper"
require "ostruct"

class PaymentCallbacksControllerTest < ActionDispatch::IntegrationTest
  test "a successful registration callback marks it paid and redirects with the receipt" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_cb1")

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb1", status: "captured", amount: registration.amount_paise) do
        get registration_payment_callback_path(registration), params: {
          razorpay_payment_link_id: "plink_cb1", razorpay_payment_link_reference_id: registration.receipt,
          razorpay_payment_link_status: "paid", razorpay_payment_id: "pay_cb1", razorpay_signature: "sig"
        }
      end
    end

    assert_redirected_to "#{course_path}?paid_receipt=#{registration.receipt}#register"
    assert registration.reload.paid?
  end

  test "a callback with no razorpay_payment_id redirects without marking paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_cb2")

    get registration_payment_callback_path(registration)

    assert_redirected_to "#{course_path}?payment_failed=1#register"
    assert_not registration.reload.paid?
  end

  test "a forged signature on the callback does not mark paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_cb3")

    Razorpay::Utility.stub :verify_payment_link_signature, ->(*) { raise SecurityError } do
      get registration_payment_callback_path(registration), params: {
        razorpay_payment_link_id: "plink_cb3", razorpay_payment_link_reference_id: registration.receipt,
        razorpay_payment_link_status: "paid", razorpay_payment_id: "pay_fake", razorpay_signature: "forged"
      }
    end

    assert_redirected_to "#{course_path}?payment_failed=1#register"
    assert registration.reload.failed?
  end

  test "an unknown registration id redirects to payment_failed instead of erroring" do
    get registration_payment_callback_path(999_999_999), params: { razorpay_payment_id: "pay_x" }
    assert_redirected_to "#{course_path}?payment_failed=1#register"
  end

  test "THE CRITICAL CASE: a payment is still recorded even while the site is in maintenance mode or locked" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_payment_link_id: "plink_cb4")
    SiteSetting.current.update!(maintenance_mode: true, hosting_expired: true)

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb4", status: "captured", amount: registration.amount_paise) do
        get registration_payment_callback_path(registration), params: {
          razorpay_payment_link_id: "plink_cb4", razorpay_payment_link_reference_id: registration.receipt,
          razorpay_payment_link_status: "paid", razorpay_payment_id: "pay_cb4", razorpay_signature: "sig"
        }
      end
    end

    assert registration.reload.paid?, "a real captured payment must be recorded no matter what the site switches are set to"
  end

  test "a successful balance callback credits the registration and redirects to pay-balance" do
    registration = registrations(:paid_one)
    payment = registration.balance_payments.create!(amount_paise: 400_000, razorpay_payment_link_id: "plink_cb5")

    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_cb5", status: "captured", amount: 400_000) do
        get balance_payment_callback_path(payment), params: {
          razorpay_payment_link_id: "plink_cb5", razorpay_payment_link_reference_id: "ref",
          razorpay_payment_link_status: "paid", razorpay_payment_id: "pay_cb5", razorpay_signature: "sig"
        }
      end
    end

    assert_redirected_to pay_balance_path(paid_receipt: registration.receipt)
    assert payment.reload.paid?
    assert_equal 600_000, registration.reload.amount_paise
  end

  test "a failed balance callback redirects to pay-balance with payment_failed and credits nothing" do
    registration = registrations(:paid_one)
    payment = registration.balance_payments.create!(amount_paise: 400_000, razorpay_payment_link_id: "plink_cb6")

    get balance_payment_callback_path(payment)

    assert_redirected_to pay_balance_path(payment_failed: 1)
    assert_not payment.reload.paid?
    assert_equal 200_000, registration.reload.amount_paise
  end
end
