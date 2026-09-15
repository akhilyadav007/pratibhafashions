require "test_helper"

class WhatsappReceiptSenderTest < ActiveSupport::TestCase
  test "sends the template with params in the order the approved template expects" do
    registration = registrations(:paid_one)
    captured = nil

    WhatsappClient.stub :send_template, ->(**kwargs) { captured = kwargs; true } do
      WhatsappReceiptSender.send(registration)
    end

    assert_equal registration.phone, captured[:to]
    assert_equal WhatsappReceiptSender::TEMPLATE_NAME, captured[:template]
    assert_equal [
      registration.name,
      registration.receipt,
      "₹#{registration.amount_paise / 100}",
      "₹#{registration.balance_due_paise / 100}",
      registration.preferred_slot
    ], captured[:params]
  end
end
