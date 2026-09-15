class RegistrationMailer < ApplicationMailer
  def confirmation(registration)
    @registration = registration
    mail to: registration.email, subject: "Seat booked — Pratibha Fashion Designing"
  end
end
