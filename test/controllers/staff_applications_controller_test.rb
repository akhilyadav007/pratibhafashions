require "test_helper"
require "ostruct"

class StaffApplicationsControllerTest < ActionDispatch::IntegrationTest
  FAKE_LINK = { "id" => "plink_staff_1", "short_url" => "https://rzp.io/i/staff1" }.freeze

  def apply(phone: "9876500003", **extra)
    post careers_path, params: {
      staff_application: { name: "Sunita Verma", phone: phone, role: "Master cutter" }.merge(extra)
    }
  end

  test "new renders the form and shows the current fee" do
    get careers_path
    assert_response :success
    assert_select ".fee-note", /₹100/
    assert_select "input[type=submit][value=?]", "Submit & pay ₹100"
  end

  test "with a fee, submitting saves a pending application and sends the applicant to Razorpay" do
    created = nil
    RazorpayPaymentLink.stub :create, ->(**args) { created = args; FAKE_LINK } do
      assert_difference "StaffApplication.count", 1 do
        assert_no_enqueued_emails { apply(fee_paise: 1) } # a tampered fee is ignored
      end
    end

    app = StaffApplication.last
    assert_redirected_to "https://rzp.io/i/staff1"
    assert app.payment_pending?
    assert_equal 10_000, app.fee_paise
    assert_match(/\APFS-[0-9A-F]{8}\z/, app.receipt)
    assert_equal 10_000, created[:amount]
    assert_equal app.receipt, created[:reference_id]
    assert_equal "plink_staff_1", app.razorpay_payment_link_id
  end

  test "with the fee set to zero, submitting goes straight through and emails as before" do
    SiteSetting.current.update!(staff_fee_paise: 0)
    assert_difference "StaffApplication.count", 1 do
      assert_enqueued_emails(1) { apply }
    end
    assert_redirected_to careers_thanks_path
    assert StaffApplication.last.payment_not_required?
  end

  test "if Razorpay is down the application is kept and the applicant can retry" do
    RazorpayPaymentLink.stub :create, ->(**) { raise Razorpay::Error.new("down", 502) } do
      assert_difference("StaffApplication.count", 1) { apply }
    end
    app = StaffApplication.last
    assert_redirected_to careers_pay_path(app.receipt)
    follow_redirect!
    assert_select ".err", /dobara try/
  end

  test "retrying payment reuses the same Razorpay link instead of making another" do
    RazorpayPaymentLink.stub(:create, FAKE_LINK) { apply }
    app = StaffApplication.last

    get careers_pay_path(app.receipt)
    assert_response :success
    assert_select ".summary", /#{app.receipt}/

    RazorpayPaymentLink.stub :create, ->(**) { flunk "should reuse the existing link" } do
      post careers_pay_path(app.receipt)
    end
    assert_redirected_to "https://rzp.io/i/staff1"
  end

  test "a paid application's payment page goes to the confirmation instead" do
    app = staff_applications(:new_applicant)
    app.update!(fee_paise: 10_000, receipt: "PFS-PAID0001", payment_status: "paid")
    get careers_pay_path(app.receipt)
    assert_redirected_to careers_thanks_path(receipt: app.receipt)
    follow_redirect!
    assert_select ".done", /PFS-PAID0001/
  end

  test "a filled honeypot pretends success without saving anything" do
    assert_no_difference "StaffApplication.count" do
      post careers_path, params: {
        staff_application: { name: "Bot", phone: "9876500004", role: "Tailor" },
        nickname: "I am a bot"
      }
    end
    assert_redirected_to careers_thanks_path
  end

  test "rate limits repeated submissions" do
    RazorpayPaymentLink.stub :create, ->(**) { { "id" => "plink_#{SecureRandom.hex(3)}", "short_url" => "https://rzp.io/i/x" } } do
      5.times { |i| apply(phone: "98765000#{10 + i}") }
      apply(phone: "9876500099")
    end
    assert_response :too_many_requests
  end
end
