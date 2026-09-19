require "test_helper"

class ReceiptsControllerTest < ActionDispatch::IntegrationTest
  test "serves the PDF for a paid registration's receipt code" do
    get receipt_path(registrations(:paid_one).receipt)

    assert_response :success
    assert_equal "application/pdf", response.media_type
  end

  test "404s for a receipt code that isn't paid" do
    get receipt_path(registrations(:pending_one).receipt)

    assert_response :not_found
  end

  test "404s for a receipt code that doesn't exist" do
    get receipt_path("PFD-NOPE1234")

    assert_response :not_found
  end
end
