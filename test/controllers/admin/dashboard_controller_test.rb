require "test_helper"

class Admin::DashboardControllerTest < ActionDispatch::IntegrationTest
  test "shows the total balance still to collect across paid registrations" do
    sign_in_as admin_users(:pratibha)

    get admin_root_path

    assert_response :success
    assert_match "Balance still to collect", response.body
    assert_match "₹8,000", response.body # paid_one owes 8,000
  end
end
