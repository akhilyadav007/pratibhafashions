require "test_helper"
require "csv"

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

  test "recording the full balance clears it" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)

    post record_payment_admin_registration_path(paid), params: { amount_rupees: "8000", note: "cash" }

    assert_redirected_to admin_registration_path(paid)
    paid.reload
    assert_equal 0, paid.balance_due_paise
    assert_match "₹8,000 received offline", paid.notes
    assert_match "cash", paid.notes
  end

  test "partial offline payments add up until fully paid" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)

    post record_payment_admin_registration_path(paid), params: { amount_rupees: "3,000" }
    assert_equal 500_000, paid.reload.balance_due_paise
    assert_equal "Recorded. ₹5,000 still due.", flash[:notice]

    post record_payment_admin_registration_path(paid), params: { amount_rupees: "5000" }
    assert_equal 0, paid.reload.balance_due_paise
    assert_equal "Recorded. Balance cleared.", flash[:notice]
  end

  test "rejects zero, junk, and more-than-due amounts" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)

    [ "0", "abc", "", "9000" ].each do |bad|
      post record_payment_admin_registration_path(paid), params: { amount_rupees: bad }
      assert flash[:alert].present?, "#{bad.inspect} should be rejected"
      assert_equal 800_000, paid.reload.balance_due_paise
    end
  end

  test "recording a payment does nothing when no balance is due" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    paid.update!(amount_paise: paid.batch.fees_paise)

    post record_payment_admin_registration_path(paid), params: { amount_rupees: "100" }

    assert_equal "Nothing to record - no balance due on a paid registration.", flash[:alert]
  end

  test "the list shows each paid registration's balance due" do
    sign_in_as admin_users(:pratibha)

    get admin_registrations_path

    assert_response :success
    assert_match "₹8,000", response.body
  end

  test "a registration page lists the history for its phone with the total still due" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    Registration.create!(
      batch: paid.batch, name: "Second Booking", phone: paid.phone, amount_paise: 200_000,
      receipt: "PFD-HISTORY", status: "paid"
    )

    get admin_registration_path(paid)

    assert_response :success
    assert_match "All registrations on #{paid.phone}", response.body
    assert_match "still due ₹6,000", response.body # 10,000 fee - (2,000 + 2,000) paid
  end

  test "the list can be filtered by batch and shows each registration's batch" do
    sign_in_as admin_users(:pratibha)
    old = Registration.create!(batch: batches(:archived), name: "Old Timer", phone: "9333333333",
                               amount_paise: 100_000, receipt: "PFD-OLD1", status: "paid")

    get admin_registrations_path, params: { batch_id: batches(:archived).id }

    assert_match old.name, response.body
    assert_no_match registrations(:paid_one).name, response.body
  end

  test "one student's history exports across every batch, matched by phone" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    Registration.create!(batch: batches(:archived), name: "Paid Student", phone: paid.phone,
                         amount_paise: 100_000, receipt: "PFD-OLD2", status: "paid")

    get student_export_admin_registration_path(paid)

    rows = CSV.parse(response.body)
    assert_equal "Batch", rows.first.first
    assert_equal [ "Old Batch", "November 2026" ].sort, rows.drop(1).map(&:first).sort
    assert_equal 3, rows.size
  end

  test "manual entry can be added to a chosen batch" do
    sign_in_as admin_users(:pratibha)

    assert_difference -> { batches(:archived).registrations.count }, 1 do
      post admin_registrations_path, params: { registration: {
        batch_id: batches(:archived).id, name: "Walk In", phone: "9444444444", status: "paid", amount_rupees: "1000"
      } }
    end
  end
end
