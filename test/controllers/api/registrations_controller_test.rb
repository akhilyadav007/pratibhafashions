require "test_helper"

class Api::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @batch = batches(:november)
  end

  test "create builds the payment link server-side and ignores any client-supplied amount" do
    fake_link = { "id" => "plink_test123", "short_url" => "https://rzp.io/rzp/test123" }

    RazorpayPaymentLink.stub :create, fake_link do
      post api_registrations_path, params: {
        name: "Ananya Sharma", phone: "9876500000", city: "Indore",
        experience_level: "Bilkul beginner", preferred_slot: "Morning (10 am – 12 pm)",
        amount: 1, amount_paise: 1 # tamper attempt — must be ignored either way
      }, as: :json
    end

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal "https://rzp.io/rzp/test123", body["short_url"]

    registration = Registration.find(body["id"])
    assert_equal @batch.booking_paise, registration.amount_paise
    assert_equal "plink_test123", registration.razorpay_payment_link_id
  end

  test "create refuses when the batch is already full" do
    @batch.update!(seat_limit: 1) # fixtures already give this batch 1 paid registration
    post api_registrations_path, params: { name: "Late Comer", phone: "9876500001" }, as: :json
    assert_response :gone
    assert_equal "batch full", JSON.parse(response.body)["error"]
  end

  test "create surfaces a clean error instead of a 500 when Razorpay itself fails" do
    RazorpayPaymentLink.stub :create, ->(*) { raise Razorpay::Error.new("failed", 401) } do
      post api_registrations_path, params: { name: "Ananya Sharma", phone: "9876500000" }, as: :json
    end
    assert_response :bad_gateway
  end

  test "create lets a phone that has already paid register again - it is not blocked" do
    paid = registrations(:paid_one)
    fake_link = { "id" => "plink_again", "short_url" => "https://rzp.io/rzp/again" }

    RazorpayPaymentLink.stub :create, fake_link do
      post api_registrations_path, params: { name: "Second Time", phone: paid.phone }, as: :json
    end

    assert_response :success
  end
end
