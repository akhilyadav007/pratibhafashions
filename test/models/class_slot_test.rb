require "test_helper"

class ClassSlotTest < ActiveSupport::TestCase
  test "only enabled timings are offered, in order" do
    assert_equal [ "Morning (10 am – 12 pm)" ], ClassSlot.active_labels

    class_slots(:afternoon).update!(active: true)
    assert_equal [ "Morning (10 am – 12 pm)", "Afternoon (1 pm – 3 pm)" ], ClassSlot.active_labels
  end

  test "all_labels includes hidden timings, for filters and old registrations" do
    assert_equal 2, ClassSlot.all_labels.size
  end

  test "labels must be present and unique" do
    assert_not ClassSlot.new(label: "").valid?
    assert_not ClassSlot.new(label: class_slots(:morning).label).valid?
  end
end
