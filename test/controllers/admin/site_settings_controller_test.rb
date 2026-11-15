require "test_helper"

class Admin::SiteSettingsControllerTest < ActionDispatch::IntegrationTest
  test "maintenance edit page redirects to login when signed out" do
    get admin_maintenance_path
    assert_redirected_to new_admin_session_path
  end

  test "site lock edit page also requires login" do
    get admin_site_lock_path
    assert_redirected_to new_admin_session_path
  end

  test "toggling maintenance mode flips it and takes effect on the public site" do
    sign_in_as admin_users(:pratibha)

    patch admin_maintenance_path, params: { maintenance_mode: "1" }
    assert_redirected_to admin_maintenance_path
    assert SiteSetting.current.maintenance_mode?

    delete admin_session_path
    get root_path
    assert_select "h1", "We'll be right back"

    sign_in_as admin_users(:pratibha)
    patch admin_maintenance_path, params: { maintenance_mode: "0" }
    assert_not SiteSetting.current.maintenance_mode?
  end

  test "toggling the site lock flips hosting_expired and takes effect on the public site" do
    sign_in_as admin_users(:pratibha)

    patch admin_site_lock_path, params: { hosting_expired: "1" }
    assert_redirected_to admin_site_lock_path
    assert SiteSetting.current.hosting_expired?

    get root_path
    assert_select "h1", "This website is temporarily offline"

    patch admin_site_lock_path, params: { hosting_expired: "0" }
    assert_not SiteSetting.current.hosting_expired?
  end

  test "a signed-in admin sees the real site during maintenance mode, visitors don't" do
    SiteSetting.current.update!(maintenance_mode: true)

    get root_path
    assert_response :service_unavailable

    sign_in_as admin_users(:pratibha)
    get course_path
    assert_response :success
    assert_select "#register"
    assert_match "Maintenance mode is ON", response.body
  end

  test "the hosting lock is not bypassed by a signed-in admin" do
    sign_in_as admin_users(:pratibha)
    SiteSetting.current.update!(hosting_expired: true)

    get root_path

    assert_response :service_unavailable
    assert_select "h1", "This website is temporarily offline"
  end

  test "hosting lock takes priority over maintenance mode" do
    SiteSetting.current.update!(maintenance_mode: true, hosting_expired: true)

    get root_path

    assert_select "h1", "This website is temporarily offline"
  end

  test "an admin can sign in while the site is locked, so it can be turned back off" do
    SiteSetting.current.update!(maintenance_mode: true, hosting_expired: true)

    sign_in_as admin_users(:pratibha)

    assert_redirected_to admin_root_path
  end

  test "the admin panel keeps working while the site is locked or under maintenance" do
    sign_in_as admin_users(:pratibha)
    SiteSetting.current.update!(maintenance_mode: true, hosting_expired: true)

    get admin_root_path
    assert_response :success
    assert_select "h1", "Dashboard"
  end

  test "the dashboard links maintenance mode but never the hidden site lock" do
    sign_in_as admin_users(:pratibha)

    get admin_root_path

    assert_select "a[href=?]", admin_maintenance_path
    assert_no_match admin_site_lock_path, response.body
  end
end
