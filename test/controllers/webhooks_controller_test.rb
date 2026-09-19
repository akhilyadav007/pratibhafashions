require "test_helper"

class WebhooksControllerTest < ActionDispatch::IntegrationTest
  test "payment.captured marks the registration paid and is idempotent on replay" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_webhook_test")

    payload = {
      event: "payment.captured",
      payload: { payment: { entity: {
        id: "pay_webhook_test", order_id: "order_webhook_test",
        amount: registration.amount_paise, status: "captured"
      } } }
    }.to_json

    Razorpay::Utility.stub :verify_webhook_signature, true do
      post webhooks_razorpay_path, params: payload,
           headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "whatever" }
    end
    assert_response :success
    registration.reload
    assert registration.paid?
    first_paid_at = registration.paid_at

    # Razorpay retries webhook delivery — a replay must not double-notify.
    assert_no_enqueued_jobs do
      Razorpay::Utility.stub :verify_webhook_signature, true do
        post webhooks_razorpay_path, params: payload,
             headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "whatever" }
      end
    end
    assert_response :success
    registration.reload
    assert_equal first_paid_at, registration.paid_at
  end

  test "payment.captured for a balance payment credits the registration, once" do
    registration = registrations(:paid_one)
    payment = registration.balance_payments.create!(amount_paise: 800_000, razorpay_order_id: "order_bal_webhook")
    body = {
      event: "payment.captured",
      payload: { payment: { entity: { id: "pay_bal_webhook", order_id: "order_bal_webhook", amount: 800_000, status: "captured" } } }
    }.to_json

    2.times do
      Razorpay::Utility.stub :verify_webhook_signature, true do
        post webhooks_razorpay_path, params: body,
             headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "whatever" }
      end
    end

    assert_response :success
    assert payment.reload.paid?
    assert_equal 0, registration.reload.balance_due_paise
  end

  test "rejects a forged webhook signature and does not mark paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_webhook_test2")

    payload = {
      event: "payment.captured",
      payload: { payment: { entity: {
        id: "pay_x", order_id: "order_webhook_test2",
        amount: registration.amount_paise, status: "captured"
      } } }
    }.to_json

    Razorpay::Utility.stub :verify_webhook_signature, ->(*) { raise SecurityError } do
      post webhooks_razorpay_path, params: payload,
           headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "forged" }
    end

    assert_response :bad_request
    registration.reload
    assert_not registration.paid?
  end

  test "ignores events for unknown orders without error" do
    payload = {
      event: "payment.captured",
      payload: { payment: { entity: {
        id: "pay_unknown", order_id: "order_does_not_exist", amount: 1, status: "captured"
      } } }
    }.to_json

    Razorpay::Utility.stub :verify_webhook_signature, true do
      post webhooks_razorpay_path, params: payload,
           headers: { "Content-Type" => "application/json", "X-Razorpay-Signature" => "whatever" }
    end

    assert_response :success
  end
end
