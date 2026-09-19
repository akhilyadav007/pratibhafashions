class Api::ReceiptsController < Api::BaseController
  rate_limit to: 20, within: 5.minutes, only: :lookup,
             with: -> { render json: { error: "too many attempts, please try again shortly" }, status: :too_many_requests }

  # Every *paid* receipt for a phone number. Failed and abandoned attempts
  # are left out on purpose - no money moved, so there's nothing to receipt.
  # The combined-PDF link carries a short-lived signed token rather than
  # the phone number, so the number never ends up in a URL.
  def lookup
    phone = params[:phone].to_s.gsub(/\D/, "")
    registrations = Registration.paid.where(phone: phone).includes(:batch).order(:paid_at, :id)

    all_url = if registrations.size > 1
      token = Rails.application.message_verifier(:receipts).generate({ phone: phone }, purpose: :all_receipts, expires_in: 15.minutes)
      all_receipts_path(token: token)
    end

    render json: {
      receipts: registrations.map do |r|
        { receipt: r.receipt, batch: r.batch.name, paid_rupees: r.amount_paise / 100, paid_on: r.paid_at&.strftime("%d %b %Y") }
      end,
      all_url: all_url
    }
  end
end
