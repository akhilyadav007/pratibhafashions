require "test_helper"

class AdminUserTest < ActiveSupport::TestCase
  test "fixture admin is valid" do
    assert admin_users(:pratibha).valid?
  end

  test "authenticates with the correct password" do
    assert admin_users(:pratibha).authenticate(ADMIN_PASSWORD)
  end

  test "does not authenticate with the wrong password" do
    assert_not admin_users(:pratibha).authenticate("wrong-password")
  end

  test "requires a unique, valid email" do
    dup = AdminUser.new(email: admin_users(:pratibha).email, name: "Someone Else", password: "whatever123")
    assert_not dup.valid?
    assert_includes dup.errors.attribute_names, :email

    bad_format = AdminUser.new(email: "not-an-email", name: "Someone", password: "whatever123")
    assert_not bad_format.valid?
  end

  test "normalizes email to lowercase and stripped" do
    admin = AdminUser.new(email: "  PRATIBHA2@Example.com  ", name: "Someone", password: "whatever123")
    admin.valid?
    assert_equal "pratibha2@example.com", admin.email
  end
end
