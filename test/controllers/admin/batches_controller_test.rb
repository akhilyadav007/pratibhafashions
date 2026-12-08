require "test_helper"
require "csv"

class Admin::BatchesControllerTest < ActionDispatch::IntegrationTest
  setup { @batch = batches(:november) }

  test "requires login" do
    get admin_batches_path
    assert_redirected_to new_admin_session_path
  end

  test "index lists every batch with its own fee, seats, collected and due" do
    sign_in_as admin_users(:pratibha)

    get admin_batches_path

    assert_response :success
    assert_select "td a", text: @batch.name
    assert_select "td a", text: batches(:archived).name
    assert_match "₹10,000", response.body
    assert_match "₹5,000", response.body # the older batch's own, different fee
  end

  test "creating a batch sets its own fee and starts closed" do
    sign_in_as admin_users(:pratibha)

    assert_difference -> { Batch.count }, 1 do
      post admin_batches_path, params: { batch: {
        name: "Batch 2", starts_on: "2027-01-10", duration_months: "4", seat_limit: "40",
        fees_rupees: "12,000", booking_rupees: "3000"
      } }
    end

    batch = Batch.find_by!(name: "Batch 2")
    assert_equal 1_200_000, batch.fees_paise
    assert_equal 300_000, batch.booking_paise
    assert_equal 4, batch.duration_months
    assert_equal Date.new(2027, 5, 10), batch.ends_on
    assert_not batch.active?
    assert @batch.reload.active?, "the running batch keeps taking registrations"
    assert_redirected_to admin_batches_path
  end

  test "editing one batch's fee leaves the others alone" do
    sign_in_as admin_users(:pratibha)

    patch admin_batch_path(@batch), params: { batch: {
      name: @batch.name, starts_on: @batch.starts_on, seat_limit: @batch.seat_limit,
      fees_rupees: "11000", booking_rupees: "2000"
    } }

    assert_equal 1_100_000, @batch.reload.fees_paise
    assert_equal 500_000, batches(:archived).reload.fees_paise
  end

  test "opening a batch keeps the other open batches open" do
    sign_in_as admin_users(:pratibha)
    other = batches(:archived)

    post activate_admin_batch_path(other)

    assert other.reload.active?
    assert @batch.reload.active?, "several batches can take registrations at once"
    assert_equal 2, Batch.open_for_registration.count
    follow_redirect!
    assert_select ".flash", /stay open/
  end

  test "closing one of several open batches leaves the rest open" do
    sign_in_as admin_users(:pratibha)
    batches(:archived).activate!

    post deactivate_admin_batch_path(@batch)

    assert_not @batch.reload.active?
    assert_equal [ batches(:archived) ], Batch.open_for_registration.to_a
  end

  test "the dashboard shows seats for every open batch" do
    sign_in_as admin_users(:pratibha)
    batches(:archived).activate!
    get admin_root_path
    assert_select ".stat-tile", text: /November 2026/
    assert_select ".stat-tile", text: /Old Batch/
  end

  test "the roster can be printed for any batch" do
    sign_in_as admin_users(:pratibha)
    get roster_admin_registrations_path(batch_id: batches(:archived).id)
    assert_response :success
    assert_select ".print-letterhead", /Old Batch/
  end

  test "closing a batch turns registration off" do
    sign_in_as admin_users(:pratibha)

    post deactivate_admin_batch_path(@batch)

    assert_not @batch.reload.active?
    assert_nil Batch.active.first
  end

  test "the batch report shows who paid, how much, and what's still due" do
    sign_in_as admin_users(:pratibha)

    get admin_batch_path(@batch)

    assert_response :success
    assert_match registrations(:paid_one).name, response.body
    assert_match "₹2,000", response.body
    assert_match "₹8,000", response.body
    assert_no_match registrations(:pending_one).name, response.body
  end

  test "exports one batch as CSV, one row per student" do
    sign_in_as admin_users(:pratibha)

    get export_admin_batch_path(@batch)

    assert_response :success
    assert_equal "text/csv", response.media_type
    rows = CSV.parse(response.body)
    assert_equal [ "Name", "Phone", "Email", "City", "Slot", "Batch fee (₹)", "Total paid (₹)", "Balance due (₹)",
                   "Receipts", "Last paid", "Notes" ], rows.first
    paid = rows.find { |r| r[1] == registrations(:paid_one).phone }
    assert_equal [ "10000.0", "2000.0", "8000.0" ], paid[5..7]
    assert_equal 2, rows.size # header + the one paid student; the pending attempt isn't a student
  end

  test "the public page follows the active batch" do
    get course_path
    assert_match "November 2026", response.body

    batches(:archived).activate!
    get course_path
    assert_match "Old Batch", response.body
    assert_match "₹5,000", response.body
  end

  test "start date and duration can be edited, and the end date follows" do
    sign_in_as admin_users(:pratibha)

    patch admin_batch_path(@batch), params: { batch: {
      name: @batch.name, starts_on: "2027-01-05", duration_months: "2", seat_limit: @batch.seat_limit,
      fees_rupees: "10000", booking_rupees: "2000"
    } }

    @batch.reload
    assert_equal Date.new(2027, 1, 5), @batch.starts_on
    assert_equal 2, @batch.duration_months
    assert_equal Date.new(2027, 3, 5), @batch.ends_on
  end

  test "rejects a nonsense duration" do
    sign_in_as admin_users(:pratibha)

    patch admin_batch_path(@batch), params: { batch: {
      name: @batch.name, starts_on: @batch.starts_on, duration_months: "0", seat_limit: @batch.seat_limit,
      fees_rupees: "10000", booking_rupees: "2000"
    } }

    assert_response :unprocessable_entity
    assert_equal 3, @batch.reload.duration_months
  end

  test "the public page shows the batch's duration and start date" do
    @batch.update!(duration_months: 4, starts_on: Date.new(2027, 1, 5))

    get course_path

    assert_match "four months.", response.body
    assert_match "4 Months", response.body
    assert_match "5 Jan", response.body
  end

  test "the same number paying twice is one student with the combined total, in reports and totals" do
    sign_in_as admin_users(:pratibha)
    paid = registrations(:paid_one)
    Registration.create!(batch: @batch, name: "Paid Student", phone: paid.phone,
                         amount_paise: 200_000, receipt: "PFD-SECOND", status: "paid")

    assert_equal 200_000 + 200_000, paid.paid_toward_batch_paise
    assert_equal 600_000, paid.balance_due_paise
    assert_equal 1, @batch.paid_seats_count, "one student, one seat"
    assert_equal 600_000, @batch.total_due_paise

    rows = CSV.parse((get export_admin_batch_path(@batch); response.body))
    assert_equal 2, rows.size
    assert_equal [ "4000.0", "6000.0" ], rows.last[6..7]
    assert_match "PFD-SECOND", rows.last[8]
  end
end
