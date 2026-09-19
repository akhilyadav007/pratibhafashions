class RegistrationMailer < ApplicationMailer
  def confirmation(registration)
    @registration = registration
    attachments["receipt-#{registration.receipt}.pdf"] = ReceiptPdf.render(registration)
    mail to: registration.email, subject: "Seat booked — Pratibha Fashions"
  end

  def balance_received(registration, payment)
    @registration = registration
    @payment = payment
    attachments["receipt-#{registration.receipt}.pdf"] = ReceiptPdf.render(registration)
    mail to: registration.email, subject: "Payment received — Pratibha Fashions"
  end
end
