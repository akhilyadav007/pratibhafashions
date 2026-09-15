# Builds the WhatsApp template params for a paid registration and sends
# it via WhatsappClient. The template itself has to be created and
# approved in Meta Business Manager before this actually delivers
# anything — see README's go-live checklist for the exact text to
# submit. Params below are filled in the same order as that template's
# {{1}}..{{5}} placeholders: name, receipt, amount paid, balance due,
# slot. If the approved template ends up with a different placeholder
# count or order, update TEMPLATE_NAME/params here to match — Meta
# rejects a send that doesn't line up with the approved template.
class WhatsappReceiptSender
  TEMPLATE_NAME = "registration_receipt"
  TEMPLATE_LANGUAGE = "en"

  def self.send(registration)
    WhatsappClient.send_template(
      to: registration.phone,
      template: TEMPLATE_NAME,
      language: TEMPLATE_LANGUAGE,
      params: [
        registration.name,
        registration.receipt,
        "₹#{registration.amount_paise / 100}",
        "₹#{registration.balance_due_paise / 100}",
        registration.preferred_slot
      ]
    )
  end
end
