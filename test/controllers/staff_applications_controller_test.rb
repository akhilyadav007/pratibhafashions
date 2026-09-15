require "test_helper"

class StaffApplicationsControllerTest < ActionDispatch::IntegrationTest
  test "new renders the form" do
    get work_with_us_path
    assert_response :success
  end

  test "a real submission saves the application and queues a notification email" do
    assert_difference "StaffApplication.count", 1 do
      assert_enqueued_emails 1 do
        post work_with_us_path, params: {
          staff_application: { name: "Sunita Verma", phone: "9876500003", role: "Master cutter" }
        }
      end
    end
    assert_redirected_to work_with_us_thanks_path
  end

  test "a filled honeypot pretends success without saving anything" do
    assert_no_difference "StaffApplication.count" do
      post work_with_us_path, params: {
        staff_application: { name: "Bot", phone: "9876500004", role: "Tailor" },
        nickname: "I am a bot"
      }
    end
    assert_redirected_to work_with_us_thanks_path
  end

  test "rate limits repeated submissions" do
    5.times do |i|
      post work_with_us_path, params: {
        staff_application: { name: "Person #{i}", phone: "98765000#{10 + i}", role: "Tailor" }
      }
    end

    post work_with_us_path, params: {
      staff_application: { name: "One Too Many", phone: "9876500099", role: "Tailor" }
    }
    assert_response :too_many_requests
  end
end
