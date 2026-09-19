require "test_helper"

class WhatsappReceiptSenderTest < ActiveSupport::TestCase
  test "sends the template with params keyed to match the approved template's placeholder names" do
    registration = registrations(:paid_one)
    captured = nil

    WhatsappClient.stub :send_template, ->(**kwargs) { captured = kwargs; true } do
      WhatsappReceiptSender.send(registration)
    end

    assert_equal registration.phone, captured[:to]
    assert_equal WhatsappReceiptSender::TEMPLATE_NAME, captured[:template]
    assert_equal({
      student_name: registration.name,
      receipt_code: registration.receipt,
      amount_paid: "₹#{registration.amount_paise / 100}",
      balance_due: "₹#{registration.balance_due_paise / 100}",
      batch_slot: registration.preferred_slot
    }, captured[:params])
  end

  test "passes the public receipt PDF link as the document header" do
    registration = registrations(:paid_one)
    captured = nil

    WhatsappClient.stub :send_template, ->(**kwargs) { captured = kwargs; true } do
      WhatsappReceiptSender.send(registration)
    end

    assert_equal Rails.application.routes.url_helpers.receipt_url(registration.receipt), captured[:document_url]
    assert_equal "receipt-#{registration.receipt}.pdf", captured[:document_filename]
  end
end
