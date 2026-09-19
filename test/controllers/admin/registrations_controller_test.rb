require "test_helper"

class Admin::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "every action redirects to login when signed out" do
    registration = registrations(:paid_one)

    get admin_registrations_path
    assert_redirected_to new_admin_session_path

    get admin_registration_path(registration)
    assert_redirected_to new_admin_session_path

    get new_admin_registration_path
    assert_redirected_to new_admin_session_path

    post admin_registrations_path, params: { registration: { name: "X" } }
    assert_redirected_to new_admin_session_path

    get edit_admin_registration_path(registration)
    assert_redirected_to new_admin_session_path

    patch admin_registration_path(registration), params: { registration: { notes: "x" } }
    assert_redirected_to new_admin_session_path

    get print_admin_registration_path(registration)
    assert_redirected_to new_admin_session_path

    get roster_admin_registrations_path
    assert_redirected_to new_admin_session_path

    get export_admin_registrations_path
    assert_redirected_to new_admin_session_path
  end

  test "signed in, can search and filter the list" do
    sign_in_as admin_users(:pratibha)

    get admin_registrations_path, params: { q: registrations(:paid_one).name }
    assert_response :success
    assert_match registrations(:paid_one).name, response.body

    get admin_registrations_path, params: { status: "paid" }
    assert_response :success
  end

  test "signed in, manual entry counts toward the seat limit like an online payment" do
    sign_in_as admin_users(:pratibha)
    batch = batches(:november)

    assert_difference -> { batch.reload.paid_seats_count }, 1 do
      post admin_registrations_path, params: {
        registration: {
          name: "Manual Entry", phone: "9876500002", status: "paid", amount_rupees: "100"
        }
      }
    end

    registration = Registration.find_by(name: "Manual Entry")
    assert registration.paid?
    assert_equal 10_000, registration.amount_paise
    assert_not_nil registration.receipt
    assert_not_nil registration.paid_at
  end

  test "signed in, can update notes and status" do
    sign_in_as admin_users(:pratibha)
    registration = registrations(:pending_one)

    patch admin_registration_path(registration), params: {
      registration: { notes: "paid balance in cash on 12th", status: "paid", amount_rupees: "20" }
    }

    assert_redirected_to admin_registration_path(registration)
    registration.reload
    assert_equal "paid balance in cash on 12th", registration.notes
    assert registration.paid?
  end

  test "signed in, print and roster views render" do
    sign_in_as admin_users(:pratibha)

    get print_admin_registration_path(registrations(:paid_one))
    assert_response :success

    get roster_admin_registrations_path
    assert_response :success
  end

  test "signed in, CSV export returns a csv file" do
    sign_in_as admin_users(:pratibha)
    get export_admin_registrations_path
    assert_response :success
    assert_match "Name,Phone", response.body
  end

  test "mark balance received clears the balance so the phone can register again" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    assert paid.balance_due_paise > 0

    post balance_received_admin_registration_path(paid)

    assert_redirected_to admin_registration_path(paid)
    paid.reload
    assert_equal 0, paid.balance_due_paise
    assert_match "Balance ₹8,000 received", paid.notes
    assert_equal 0, Registration.outstanding_balance_paise(paid.phone)
  end

  test "mark balance received does nothing for a registration with no balance due" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    paid.update!(amount_paise: paid.batch.fees_paise)

    post balance_received_admin_registration_path(paid)

    assert_redirected_to admin_registration_path(paid)
    assert_equal "Nothing to mark - no balance due on a paid registration.", flash[:alert]
  end
end
