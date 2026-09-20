require "test_helper"
require "ostruct"

class Api::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @batch = batches(:november)
  end

  test "create builds the order server-side and ignores any client-supplied amount" do
    fake_order = OpenStruct.new(id: "order_test123")

    Razorpay::Order.stub :create, fake_order do
      post api_registrations_path, params: {
        name: "Ananya Sharma", phone: "9876500000", city: "Indore",
        experience_level: "Bilkul beginner", preferred_slot: "Morning (10 am – 12 pm)",
        amount: 1, amount_paise: 1 # tamper attempt — must be ignored either way
      }, as: :json
    end

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal @batch.booking_paise, body["amount"]

    registration = Registration.find(body["id"])
    assert_equal @batch.booking_paise, registration.amount_paise
    assert_equal "order_test123", registration.razorpay_order_id
  end

  test "create refuses when the batch is already full" do
    @batch.update!(seat_limit: 1) # fixtures already give this batch 1 paid registration
    post api_registrations_path, params: { name: "Late Comer", phone: "9876500001" }, as: :json
    assert_response :gone
    assert_equal "batch full", JSON.parse(response.body)["error"]
  end

  test "create surfaces a clean error instead of a 500 when Razorpay itself fails" do
    Razorpay::Order.stub :create, ->(*) { raise Razorpay::Error.new("failed", 401) } do
      post api_registrations_path, params: { name: "Ananya Sharma", phone: "9876500000" }, as: :json
    end
    assert_response :bad_gateway
  end

  test "create lets a phone that has already paid register again - it is not blocked" do
    paid = registrations(:paid_one)

    Razorpay::Order.stub :create, OpenStruct.new(id: "order_again") do
      post api_registrations_path, params: { name: "Second Time", phone: paid.phone }, as: :json
    end

    assert_response :success
  end

  test "verify marks paid when the signature and captured payment check out" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_abc")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_abc", status: "captured", amount: registration.amount_paise) do
        post verify_api_registration_path(registration), params: {
          razorpay_order_id: "order_abc", razorpay_payment_id: "pay_abc", razorpay_signature: "whatever"
        }, as: :json
      end
    end

    assert_response :success
    registration.reload
    assert registration.paid?
    assert_equal "pay_abc", registration.razorpay_payment_id
  end

  test "verify rejects a forged signature and marks the registration failed, not paid" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_abc")

    Razorpay::Utility.stub :verify_payment_signature, ->(*) { raise SecurityError } do
      post verify_api_registration_path(registration), params: {
        razorpay_order_id: "order_abc", razorpay_payment_id: "pay_fake", razorpay_signature: "forged"
      }, as: :json
    end

    assert_response :bad_request
    registration.reload
    assert registration.failed?
  end

  test "verify rejects when Razorpay reports the payment as not captured" do
    registration = registrations(:pending_one)
    registration.update!(razorpay_order_id: "order_abc")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_abc", status: "authorized", amount: registration.amount_paise) do
        post verify_api_registration_path(registration), params: {
          razorpay_order_id: "order_abc", razorpay_payment_id: "pay_abc", razorpay_signature: "whatever"
        }, as: :json
      end
    end

    assert_response :bad_request
    registration.reload
    assert_not registration.paid?
  end

  test "create hands back a callback_url pointing at this registration's payment callback" do
    Razorpay::Order.stub :create, OpenStruct.new(id: "order_cburl") do
      post api_registrations_path, params: { name: "Ananya Sharma", phone: "9876500000" }, as: :json
    end

    body = JSON.parse(response.body)
    registration = Registration.find(body["id"])
    assert_equal registration_payment_callback_url(registration), body["callback_url"]
  end
end
