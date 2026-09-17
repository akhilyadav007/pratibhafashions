class ApplicationMailer < ActionMailer::Base
  # Must match the authenticated Gmail account exactly — Gmail's SMTP
  # relay rejects or rewrites a "from" address that doesn't match the
  # sending account, for a plain (non-Workspace) Gmail account.
  default from: "Pratibha Fashion Designing <pratibhafashions.in@gmail.com>"
  layout "mailer"
end
