# Builds the WhatsApp template params for a paid registration and sends
# it via WhatsappClient. The template itself has to be created and
# approved in Meta Business Manager before this actually delivers
# anything — see README's go-live checklist for the exact text to
# submit, and note it needs a Document header (not just a body) so the
# PDF receipt attaches. The keys below (student_name, receipt_code, ...)
# must match the {{placeholder}} names used in the approved template's
# body exactly — Meta rejects a send whose parameter names don't line
# up with the template.
class WhatsappReceiptSender
  TEMPLATE_NAME = "registration_receipt"
  TEMPLATE_LANGUAGE = "en"

  def self.send(registration)
    WhatsappClient.send_template(
      to: registration.phone,
      template: TEMPLATE_NAME,
      language: TEMPLATE_LANGUAGE,
      params: {
        student_name: registration.name,
        receipt_code: registration.receipt,
        amount_paid: "₹#{registration.amount_paise / 100}",
        balance_due: "₹#{registration.balance_due_paise / 100}",
        batch_slot: registration.preferred_slot
      },
      document_url: Rails.application.routes.url_helpers.receipt_url(registration.receipt),
      document_filename: "receipt-#{registration.receipt}.pdf"
    )
  end
end
