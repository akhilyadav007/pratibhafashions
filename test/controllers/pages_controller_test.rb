require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home renders every section" do
    get root_path
    assert_response :success
    assert_select "#course"
    assert_select "#studio"
    assert_select "#designer"
    assert_select "#work"
    assert_select "#register"
  end

  test "the booked step has a receipt download link and the updated receipt wording" do
    get root_path

    assert_select "a[data-registration-target=receiptLink][download]"
    assert_match "aapke WhatsApp ya email par aa jayegi", response.body
  end

  test "prices shown on the page come from the active batch, not a hardcoded amount" do
    batches(:november).update!(fees_paise: 1_500_000, booking_paise: 400_000)

    get root_path

    assert_response :success
    assert_match "₹15,000", response.body
    assert_match "₹4,000", response.body
    assert_match "₹11,000", response.body # balance
  end

  test "the pay-balance page renders" do
    get pay_balance_path
    assert_response :success
    assert_select "[data-controller=balance]"
  end

  test "returning students can find receipts from the nav, the registration section and the booked step" do
    get root_path

    assert_select "header.nav nav a[href=?]", my_receipts_path, text: "Download my payment receipts"
    assert_select "#register a[href=?]", my_receipts_path, minimum: 3 # step 1, step 3, aside
    assert_select "header.nav a.receipts-bar[href=?]", my_receipts_path, text: /Download my payment receipts/
    assert_select "header.nav a.brand[href=?]", root_path
    assert_select "#register a[href=?]", pay_balance_path, count: 0 # receipt spots never point at the balance page
  end
end
