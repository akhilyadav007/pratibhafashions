require "test_helper"

class ReceiptPdfTest < ActiveSupport::TestCase
  test "renders a valid PDF for a paid registration" do
    registration = registrations(:paid_one)

    pdf_data = ReceiptPdf.render(registration)

    assert pdf_data.start_with?("%PDF"), "expected PDF output, got: #{pdf_data.byteslice(0, 20).inspect}"
  end

  test "render_all puts each receipt on its own page of a single PDF" do
    a = registrations(:paid_one)
    b = Registration.create!(batch: a.batch, name: "Second", phone: "9777777777", amount_paise: 100_000,
                             receipt: "PFD-PDFTWO", status: "paid", paid_at: Time.current)

    pdf = ReceiptPdf.render_all([ a, b ])

    assert pdf.start_with?("%PDF")
    assert_equal 2, pdf.scan(%r{/Type\s*/Page\b}).size
  end
end
