require "test_helper"

class Admin::SessionsControllerTest < ActionDispatch::IntegrationTest
  test "new renders the login form" do
    get new_admin_session_path
    assert_response :success
  end

  test "wrong password re-renders the form instead of signing in" do
    post admin_session_path, params: { email: admin_users(:pratibha).email, password: "wrong" }
    assert_response :unprocessable_entity
    assert_nil session[:admin_user_id]
  end

  test "correct credentials sign the admin in" do
    sign_in_as admin_users(:pratibha)
    assert_redirected_to admin_root_path
    assert_equal admin_users(:pratibha).id, session[:admin_user_id]
  end

  test "sign out clears the session" do
    sign_in_as admin_users(:pratibha)
    delete admin_session_path
    assert_redirected_to new_admin_session_path
    assert_nil session[:admin_user_id]
  end

  test "rate limits repeated failed attempts" do
    10.times do
      post admin_session_path, params: { email: admin_users(:pratibha).email, password: "wrong" }
    end
    assert_response :unprocessable_entity

    # The 11th attempt is redirected with a flash alert rather than the
    # request being processed at all — even with the correct password.
    post admin_session_path, params: { email: admin_users(:pratibha).email, password: ADMIN_PASSWORD }
    assert_redirected_to new_admin_session_path
    assert_nil session[:admin_user_id]
  end
end
