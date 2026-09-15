require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "home renders every section" do
    get root_path
    assert_response :success
    assert_select "#course"
    assert_select "#studio"
    assert_select "#designer"
    assert_select "#work"
    assert_select "#register"
  end
end
