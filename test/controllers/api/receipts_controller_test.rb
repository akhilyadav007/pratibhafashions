require "test_helper"

class Api::ReceiptsControllerTest < ActionDispatch::IntegrationTest
  setup { @paid = registrations(:paid_one) }

  test "lookup lists only paid receipts - never pending or failed attempts" do
    phone = @paid.phone
    Registration.create!(batch: @paid.batch, name: "Pending Try", phone: phone, amount_paise: 200_000, receipt: "PFD-PEND", status: "pending")
    Registration.create!(batch: @paid.batch, name: "Failed Try", phone: phone, amount_paise: 200_000, receipt: "PFD-FAIL", status: "failed")

    post api_receipts_lookup_path, params: { phone: phone }, as: :json

    assert_response :success
    receipts = JSON.parse(response.body)["receipts"]
    assert_equal [ @paid.receipt ], receipts.map { |r| r["receipt"] }
    assert_equal 2000, receipts.first["paid_rupees"]
    assert_equal @paid.batch.name, receipts.first["batch"]
  end

  test "lookup returns nothing for a phone that never paid" do
    post api_receipts_lookup_path, params: { phone: registrations(:pending_one).phone }, as: :json

    body = JSON.parse(response.body)
    assert_equal [], body["receipts"]
    assert_nil body["all_url"]
  end

  test "a combined-download link is offered only when there is more than one receipt" do
    post api_receipts_lookup_path, params: { phone: @paid.phone }, as: :json
    assert_nil JSON.parse(response.body)["all_url"]

    Registration.create!(batch: batches(:archived), name: "Paid Student", phone: @paid.phone,
                         amount_paise: 100_000, receipt: "PFD-SECONDPAID", status: "paid", paid_at: Time.current)
    post api_receipts_lookup_path, params: { phone: @paid.phone }, as: :json

    assert_match %r{\A/receipts/all/.+}, JSON.parse(response.body)["all_url"]
  end

  test "the combined link downloads one PDF and doesn't put the phone number in the URL" do
    Registration.create!(batch: batches(:archived), name: "Paid Student", phone: @paid.phone,
                         amount_paise: 100_000, receipt: "PFD-SECONDPAID", status: "paid", paid_at: Time.current)
    post api_receipts_lookup_path, params: { phone: @paid.phone }, as: :json
    url = JSON.parse(response.body)["all_url"]
    assert_not_includes url, @paid.phone

    get url

    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert response.body.start_with?("%PDF")
    assert_equal 2, response.body.scan(%r{/Type\s*/Page\b}).size, "one page per receipt"
  end

  test "a tampered or expired combined link is refused" do
    get all_receipts_path(token: "not-a-real-token")
    assert_response :not_found

    token = Rails.application.message_verifier(:receipts).generate({ phone: @paid.phone }, purpose: :all_receipts, expires_in: 15.minutes)
    travel 16.minutes do
      get all_receipts_path(token: token)
      assert_response :not_found
    end
  end

  test "a token minted for a different purpose doesn't work" do
    token = Rails.application.message_verifier(:receipts).generate({ phone: @paid.phone }, purpose: :something_else)
    get all_receipts_path(token: token)
    assert_response :not_found
  end

  test "the my-receipts page renders" do
    get my_receipts_path
    assert_response :success
    assert_select "[data-controller=receipts]"
  end

  test "the receipts page is receipts only - no balance-payment prompts" do
    get my_receipts_path

    assert_response :success
    assert_select "a[href=?]", pay_balance_path, text: /bhariye/i, count: 0
    assert_no_match "Pay full", response.body
  end
end
