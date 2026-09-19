# Public PDF download for a paid registration's receipt — the link sent
# in the WhatsApp message's document header. Unauthenticated by design,
# same as most payment receipt links; the receipt code carries 32 bits
# of randomness (see Registration.generate_receipt) and only ever
# exposes what's already in the WhatsApp/email receipt text itself.
class ReceiptsController < ApplicationController
  # One PDF with every paid receipt for a phone number, reached through
  # the short-lived signed link the lookup hands out.
  def all
    data = Rails.application.message_verifier(:receipts).verified(params[:token], purpose: :all_receipts)
    registrations = data && Registration.paid.where(phone: data["phone"] || data[:phone]).includes(:batch).order(:paid_at, :id)
    return head :not_found if registrations.blank?

    send_data ReceiptPdf.render_all(registrations),
      filename: "pratibha-fashions-receipts.pdf",
      type: "application/pdf",
      disposition: "attachment"
  end

  def show
    registration = Registration.paid.find_by!(receipt: params[:receipt])
    send_data ReceiptPdf.render(registration),
      filename: "receipt-#{registration.receipt}.pdf",
      type: "application/pdf",
      disposition: "inline"
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end
end
