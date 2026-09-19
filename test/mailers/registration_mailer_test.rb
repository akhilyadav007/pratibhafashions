require "test_helper"

class RegistrationMailerTest < ActionMailer::TestCase
  test "confirmation attaches the PDF receipt" do
    registration = registrations(:paid_one)
    registration.update!(email: "student@example.com")

    mail = RegistrationMailer.confirmation(registration)

    assert_equal 1, mail.attachments.size
    attachment = mail.attachments.first
    assert_equal "receipt-#{registration.receipt}.pdf", attachment.filename
    assert_equal "application/pdf", attachment.content_type.split(";").first
  end

  test "confirmation email tells the student where to get their receipt again" do
    registration = registrations(:paid_one)
    registration.update!(email: "student@example.com")

    mail = RegistrationMailer.confirmation(registration)

    assert_match "/my-receipts", mail.text_part.body.to_s
    assert_match "/my-receipts", mail.html_part.body.to_s
  end
end
