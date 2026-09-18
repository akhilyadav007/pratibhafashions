require "test_helper"

class Admin::BatchesControllerTest < ActionDispatch::IntegrationTest
  test "redirects to login when signed out" do
    get edit_admin_batch_path
    assert_redirected_to new_admin_session_path
  end

  test "edit renders the active batch's amounts in rupees" do
    sign_in_as admin_users(:pratibha)
    get edit_admin_batch_path
    assert_response :success
    assert_select "input[name=?][value=?]", "batch[fees_rupees]", "10000.0"
    assert_select "input[name=?][value=?]", "batch[booking_rupees]", "2000.0"
  end

  test "update converts rupees to paise and takes effect immediately" do
    sign_in_as admin_users(:pratibha)
    batch = batches(:november)

    patch admin_batch_path, params: {
      batch: {
        name: batch.name, starts_on: batch.starts_on, seat_limit: batch.seat_limit,
        fees_rupees: "12000", booking_rupees: "3000"
      }
    }

    assert_redirected_to admin_root_path
    batch.reload
    assert_equal 1_200_000, batch.fees_paise
    assert_equal 300_000, batch.booking_paise
  end
end
