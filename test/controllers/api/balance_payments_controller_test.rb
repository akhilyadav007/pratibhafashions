require "test_helper"
require "ostruct"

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

  test "create for the full balance builds the order server-side" do
    Razorpay::Order.stub :create, ->(**args) { assert_equal 800_000, args[:amount]; OpenStruct.new(id: "order_full") } do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "full" }, as: :json
    end

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 800_000, body["amount"]
    assert_equal "order_full", BalancePayment.find(body["id"]).razorpay_order_id
  end

  test "create for an installment charges half" do
    Razorpay::Order.stub :create, ->(**args) { assert_equal 400_000, args[:amount]; OpenStruct.new(id: "order_half") } do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "installment" }, as: :json
    end

    assert_response :success
    assert_equal 400_000, JSON.parse(response.body)["amount"]
  end

  test "create ignores any client-supplied amount" do
    Razorpay::Order.stub :create, ->(**args) { assert_equal 800_000, args[:amount]; OpenStruct.new(id: "order_x") } do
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

  test "verify marks the payment paid and returns what's left" do
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_v1")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_v1", status: "captured", amount: 400_000) do
        post verify_api_balance_payment_path(payment), params: {
          razorpay_order_id: "order_v1", razorpay_payment_id: "pay_v1", razorpay_signature: "sig"
        }, as: :json
      end
    end

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 4000, body["paid_rupees"]
    assert_equal 4000, body["balance_due_rupees"]
    assert payment.reload.paid?
  end

  test "verify rejects a forged signature and does not credit anything" do
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_v2")

    Razorpay::Utility.stub :verify_payment_signature, ->(*) { raise SecurityError } do
      post verify_api_balance_payment_path(payment), params: {
        razorpay_order_id: "order_v2", razorpay_payment_id: "pay_fake", razorpay_signature: "forged"
      }, as: :json
    end

    assert_response :bad_request
    assert payment.reload.failed?
    assert_equal 200_000, @registration.reload.amount_paise
  end

  test "verify rejects when the captured amount doesn't match" do
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_v3")

    Razorpay::Utility.stub :verify_payment_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_v3", status: "captured", amount: 100) do
        post verify_api_balance_payment_path(payment), params: {
          razorpay_order_id: "order_v3", razorpay_payment_id: "pay_v3", razorpay_signature: "sig"
        }, as: :json
      end
    end

    assert_response :bad_request
    assert_not payment.reload.paid?
  end

  test "create hands back a callback_url pointing at this payment's balance callback" do
    Razorpay::Order.stub :create, OpenStruct.new(id: "order_bal_cburl") do
      post api_balance_payments_path, params: { registration_id: @registration.id, phone: @registration.phone, option: "full" }, as: :json
    end

    body = JSON.parse(response.body)
    payment = BalancePayment.find(body["id"])
    assert_equal balance_payment_callback_url(payment), body["callback_url"]
  end
end
