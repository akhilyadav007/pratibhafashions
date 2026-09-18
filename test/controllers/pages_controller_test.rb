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

  test "prices shown on the page come from the active batch, not a hardcoded amount" do
    batches(:november).update!(fees_paise: 1_500_000, booking_paise: 400_000)

    get root_path

    assert_response :success
    assert_match "₹15,000", response.body
    assert_match "₹4,000", response.body
    assert_match "₹11,000", response.body # balance
  end
end
