require "test_helper"

class Api::BalancePaymentsControllerTest < ActionDispatch::IntegrationTest
  setup { @registration = registrations(:paid_one) } # phone 9111111111, owes 8,000

  test "lookup lists what a phone owes, with a shortened name and the installment amount" do
    post lookup_api_balance_payments_path, params: { phone: @registration.phone }, as: :json

    assert_response :success
    entry = JSON.parse(response.body)["registrations"].first
    assert_equal "Paid S.", entry["name"]
    assert_equal 8000, entry["balance_due_rupees"]
    assert_equal 4000, entry["installment_rupees"]
  end

  test "lookup returns nothing for a phone that owes nothing, or never paid" do
    post lookup_api_balance_payments_path, params: { phone: registrations(:pending_one).phone }, as: :json
    assert_equal [], JSON.parse(response.body)["registrations"]
  end

  test "create for the full balance builds the payment link server-side" do
    RazorpayPaymentLink.stub :create, ->(**args) {
      assert_equal 800_000, args[:amount]
      { "id" => "plink_full", "short_url" => "https://rzp.io/rzp/full" }
    } do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "full" }, as: :json
    end

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal "https://rzp.io/rzp/full", body["short_url"]
    assert_equal "plink_full", BalancePayment.find(body["id"]).razorpay_payment_link_id
  end

  test "create for an installment charges half" do
    RazorpayPaymentLink.stub :create, ->(**args) {
      assert_equal 400_000, args[:amount]
      { "id" => "plink_half", "short_url" => "https://rzp.io/rzp/half" }
    } do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "installment" }, as: :json
    end

    assert_response :success
  end

  test "create ignores any client-supplied amount" do
    RazorpayPaymentLink.stub :create, ->(**args) {
      assert_equal 800_000, args[:amount]
      { "id" => "plink_x", "short_url" => "https://rzp.io/rzp/x" }
    } do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "full", amount: 1, amount_paise: 1 }, as: :json
    end
    assert_response :success
  end

  test "create refuses if the phone doesn't match the registration" do
    post api_balance_payments_path, params: { registration_id: @registration.id, phone: "9000000000", option: "full" }, as: :json
    assert_response :not_found
  end

  test "create refuses when nothing is due" do
    @registration.update!(amount_paise: @registration.batch.fees_paise)
    post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "full" }, as: :json
    assert_response :unprocessable_entity
  end
end
