require "test_helper"

class StaffApplicationTest < ActiveSupport::TestCase
  def valid_attributes
    { name: "Test Applicant", phone: "9876543210", role: "Tailor" }
  end

  test "fixtures are valid" do
    assert staff_applications(:new_applicant).valid?
    assert staff_applications(:shortlisted_applicant).valid?
  end

  test "valid with minimum required attributes" do
    assert StaffApplication.new(valid_attributes).valid?
  end

  test "requires a 10-digit phone" do
    app = StaffApplication.new(valid_attributes.merge(phone: "123"))
    assert_not app.valid?
    assert_includes app.errors.attribute_names, :phone
  end

  test "role must be one of the known ROLES" do
    app = StaffApplication.new(valid_attributes.merge(role: "CEO"))
    assert_not app.valid?
    assert_includes app.errors.attribute_names, :role
  end

  test "email is optional but validated when present" do
    assert StaffApplication.new(valid_attributes.merge(email: "")).valid?
    assert_not StaffApplication.new(valid_attributes.merge(email: "nope")).valid?
  end

  test "defaults to received status" do
    assert StaffApplication.new(valid_attributes).received?
  end

  test "status enum values are received/shortlisted/rejected/hired" do
    assert_equal %w[received shortlisted rejected hired], StaffApplication.statuses.keys
  end

  # Regression test: "new" as an enum value generates a class-level scope
  # method that would shadow ActiveRecord's own .new, breaking every
  # StaffApplication.new call across the app. The status values were
  # renamed specifically to avoid this — this test pins that decision.
  test "StaffApplication.new still builds an unsaved record" do
    app = StaffApplication.new(valid_attributes)
    assert_instance_of StaffApplication, app
    assert_not app.persisted?
  end
end
