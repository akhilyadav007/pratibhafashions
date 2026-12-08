require "test_helper"

class BatchTest < ActiveSupport::TestCase
  test "fixture batch is valid" do
    assert batches(:november).valid?
  end

  test "requires name, starts_on, and positive amounts" do
    batch = Batch.new
    assert_not batch.valid?
    assert_includes batch.errors.attribute_names, :name
    assert_includes batch.errors.attribute_names, :starts_on
    assert_includes batch.errors.attribute_names, :seat_limit
    assert_includes batch.errors.attribute_names, :fees_paise
    assert_includes batch.errors.attribute_names, :booking_paise
  end

  test "seats_left counts only paid registrations" do
    batch = batches(:november)
    # fixtures give this batch 1 paid + 1 pending registration
    assert_equal batch.seat_limit - 1, batch.seats_left
  end

  test "full? is true once paid seats reach seat_limit" do
    batch = batches(:november)
    batch.update!(seat_limit: 1)
    assert batch.full?
  end

  test "full? is false with seats remaining" do
    assert_not batches(:november).full?
  end

  test "active scope excludes inactive batches" do
    assert_includes Batch.active, batches(:november)
    assert_not_includes Batch.active, batches(:archived)
  end

  test "several batches can be open at once, soonest first, and the next upcoming one with seats is featured" do
    later = Batch.create!(name: "March 2027", starts_on: Date.current + 90, seat_limit: 20,
                          fees_paise: 1_000_000, booking_paise: 200_000, duration_months: 3, active: true)
    sooner = Batch.create!(name: "January 2027", starts_on: Date.current + 30, seat_limit: 20,
                           fees_paise: 1_000_000, booking_paise: 200_000, duration_months: 3, active: true)
    batches(:archived).activate!

    assert batches(:november).reload.active?, "opening one batch doesn't close another"
    assert_equal [ batches(:archived), batches(:november), sooner, later ], Batch.open_for_registration.to_a
    assert_equal sooner, Batch.featured
    assert_match(/January 2027 · starts .* · 20 seats left/, sooner.option_label)
  end
end
