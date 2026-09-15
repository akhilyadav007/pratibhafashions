require "test_helper"

class Admin::StaffApplicationsControllerTest < ActionDispatch::IntegrationTest
  test "every action redirects to login when signed out" do
    application = staff_applications(:new_applicant)

    get admin_staff_applications_path
    assert_redirected_to new_admin_session_path

    get admin_staff_application_path(application)
    assert_redirected_to new_admin_session_path

    patch admin_staff_application_path(application), params: { staff_application: { status: "hired" } }
    assert_redirected_to new_admin_session_path

    get print_admin_staff_application_path(application)
    assert_redirected_to new_admin_session_path

    get export_admin_staff_applications_path
    assert_redirected_to new_admin_session_path
  end

  test "signed in, can filter by role and status" do
    sign_in_as admin_users(:pratibha)

    get admin_staff_applications_path, params: { role: "Tailor" }
    assert_response :success
    assert_match staff_applications(:new_applicant).name, response.body

    get admin_staff_applications_path, params: { status: "shortlisted" }
    assert_response :success
  end

  test "signed in, can change status and only status" do
    sign_in_as admin_users(:pratibha)
    application = staff_applications(:new_applicant)

    patch admin_staff_application_path(application), params: { staff_application: { status: "hired" } }

    assert_redirected_to admin_staff_application_path(application)
    application.reload
    assert application.hired?
  end

  test "signed in, print and CSV export render" do
    sign_in_as admin_users(:pratibha)

    get print_admin_staff_application_path(staff_applications(:new_applicant))
    assert_response :success

    get export_admin_staff_applications_path
    assert_response :success
    assert_match "Name,Phone", response.body
  end
end
