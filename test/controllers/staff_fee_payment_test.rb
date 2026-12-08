require "test_helper"
require "ostruct"

# The registration fee being confirmed: by the browser callback, by the
# webhook, and the admin setting that controls the amount.
class StaffFeePaymentTest < ActionDispatch::IntegrationTest
  setup do
    @app = staff_applications(:new_applicant)
    @app.update!(fee_paise: 10_000, receipt: "PFS-TEST0001", payment_status: "pending",
                 razorpay_payment_link_id: "plink_staff_t", razorpay_payment_link_url: "https://rzp.io/i/t")
  end

  def callback_params(payment_id = "pay_staff_1")
    { razorpay_payment_link_id: "plink_staff_t", razorpay_payment_link_reference_id: @app.receipt,
      razorpay_payment_link_status: "paid", razorpay_payment_id: payment_id, razorpay_signature: "sig" }
  end

  test "a verified callback marks the fee paid, emails Pratibha once, and confirms" do
    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_staff_1", status: "captured", amount: 10_000) do
        assert_enqueued_emails(1) { get staff_payment_callback_path(@app), params: callback_params }
        assert_no_enqueued_emails { get staff_payment_callback_path(@app), params: callback_params } # replay
      end
    end
    assert_redirected_to careers_thanks_path(receipt: @app.receipt)
    @app.reload
    assert @app.payment_paid?
    assert @app.received?, "hiring status is untouched"
    assert_equal "pay_staff_1", @app.razorpay_payment_id
    assert @app.paid_at.present?
  end

  test "a payment for the wrong amount is not accepted" do
    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_staff_1", status: "captured", amount: 100) do
        get staff_payment_callback_path(@app), params: callback_params
      end
    end
    assert_redirected_to careers_pay_path(@app.receipt, payment_failed: 1)
    assert_not @app.reload.payment_paid?
  end

  test "a forged signature marks the payment failed without touching the hiring status" do
    Razorpay::Utility.stub :verify_payment_link_signature, ->(*) { raise SecurityError } do
      get staff_payment_callback_path(@app), params: callback_params
    end
    assert_redirected_to careers_pay_path(@app.receipt, payment_failed: 1)
    @app.reload
    assert @app.payment_failed?
    assert @app.received?
  end

  test "coming back without paying shows the retry page" do
    get staff_payment_callback_path(@app)
    assert_redirected_to careers_pay_path(@app.receipt, payment_failed: 1)
    follow_redirect!
    assert_select ".err", /complete nahi hua/
    assert_select "form[action=?]", careers_pay_path(@app.receipt)
  end

  test "the webhook marks the fee paid even if the browser never came back" do
    payload = { event: "payment_link.paid", payload: {
      payment_link: { entity: { id: "plink_staff_t", status: "paid" } },
      payment: { entity: { id: "pay_staff_wh", amount: 10_000, status: "captured" } }
    } }.to_json
    Razorpay::Utility.stub :verify_webhook_signature, true do
      assert_enqueued_emails(1) do
        post webhooks_razorpay_path, params: payload, headers: { "CONTENT_TYPE" => "application/json", "X-Razorpay-Signature" => "s" }
      end
    end
    assert_response :ok
    assert @app.reload.payment_paid?
  end

  test "admin can change the fee, turn it off, and gets an error for nonsense" do
    sign_in_as admin_users(:pratibha)

    get admin_staff_fee_path
    assert_response :success
    assert_select ".flash", /₹100/

    patch admin_staff_fee_path, params: { staff_fee_rupees: "250" }
    assert_redirected_to admin_staff_fee_path
    assert_equal 25_000, SiteSetting.current.staff_fee_paise

    patch admin_staff_fee_path, params: { staff_fee_rupees: "0" }
    assert_equal 0, SiteSetting.current.reload.staff_fee_paise

    patch admin_staff_fee_path, params: { staff_fee_rupees: "-5" }
    assert_response :unprocessable_entity
    assert_equal 0, SiteSetting.current.reload.staff_fee_paise
  end

  test "the fee page needs an admin login" do
    get admin_staff_fee_path
    assert_redirected_to new_admin_session_path
  end

  test "admin list and export show the fee status" do
    sign_in_as admin_users(:pratibha)
    get admin_staff_applications_path(payment: "pending")
    assert_select "td", /not paid yet/
    get export_admin_staff_applications_path
    assert_includes response.body, "PFS-TEST0001"
  end
end
