require "test_helper"

class Admin::ClassSlotsControllerTest < ActionDispatch::IntegrationTest
  test "requires login" do
    get admin_class_slots_path
    assert_redirected_to new_admin_session_path
  end

  test "lists timings" do
    sign_in_as admin_users(:pratibha)
    get admin_class_slots_path
    assert_response :success
    assert_select "td", text: "Morning (10 am – 12 pm)"
  end

  test "toggling a timing shows or hides it on the public registration form" do
    sign_in_as admin_users(:pratibha)

    get course_path
    assert_select "#t option", count: 1

    patch admin_class_slot_path(class_slots(:afternoon))
    assert class_slots(:afternoon).reload.active?

    get course_path
    assert_select "#t option", count: 2

    patch admin_class_slot_path(class_slots(:afternoon))
    assert_not class_slots(:afternoon).reload.active?
  end

  test "adds a new timing, shown by default" do
    sign_in_as admin_users(:pratibha)

    assert_difference -> { ClassSlot.count }, 1 do
      post admin_class_slots_path, params: { class_slot: { label: "Evening (5 pm – 7 pm)" } }
    end

    assert ClassSlot.find_by(label: "Evening (5 pm – 7 pm)").active?
    assert_redirected_to admin_class_slots_path
  end

  test "rejects a blank or duplicate timing" do
    sign_in_as admin_users(:pratibha)

    assert_no_difference -> { ClassSlot.count } do
      post admin_class_slots_path, params: { class_slot: { label: "" } }
      post admin_class_slots_path, params: { class_slot: { label: class_slots(:morning).label } }
    end
    assert_response :unprocessable_entity
  end

  test "deletes a timing" do
    sign_in_as admin_users(:pratibha)

    assert_difference -> { ClassSlot.count }, -1 do
      delete admin_class_slot_path(class_slots(:afternoon))
    end
  end
end
