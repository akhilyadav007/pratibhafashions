# Public PDF download for a paid registration's receipt — the link sent
# in the WhatsApp message's document header. Unauthenticated by design,
# same as most payment receipt links; the receipt code carries 32 bits
# of randomness (see Registration.generate_receipt) and only ever
# exposes what's already in the WhatsApp/email receipt text itself.
class ReceiptsController < ApplicationController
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
