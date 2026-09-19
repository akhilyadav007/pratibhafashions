require "test_helper"

class ReceiptPdfTest < ActiveSupport::TestCase
  test "renders a valid PDF for a paid registration" do
    registration = registrations(:paid_one)

    pdf_data = ReceiptPdf.render(registration)

    assert pdf_data.start_with?("%PDF"), "expected PDF output, got: #{pdf_data.byteslice(0, 20).inspect}"
  end
end
