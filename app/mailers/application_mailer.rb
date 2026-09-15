class ApplicationMailer < ActionMailer::Base
  # Placeholder sender — needs a real domain/mailbox and SMTP credentials
  # in credentials before launch (see the go-live checklist).
  default from: "Pratibha Fashion Designing <no-reply@pratibhafashiondesigning.com>"
  layout "mailer"
end
