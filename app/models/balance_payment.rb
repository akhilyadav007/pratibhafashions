# One online payment toward what a student still owes after the
# registration amount (the full balance, or one half of it). Same shape
# as the registration payment: created with a Razorpay order, marked paid
# by either the browser's verify call or the payment.captured webhook.
class BalancePayment < ApplicationRecord
  belongs_to :registration

  enum :status, { pending: "pending", paid: "paid", failed: "failed" },
       default: "pending", validate: true

  validates :amount_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :razorpay_order_id, uniqueness: true, allow_nil: true

  # Idempotent - Razorpay retries webhooks and either path can arrive
  # first. Adds the amount to what the registration has paid, so the
  # balance and the "number is free again" rule follow automatically.
  def mark_paid!(payment_id)
    with_lock do
      next if paid?

      update!(status: "paid", razorpay_payment_id: payment_id, paid_at: Time.current)
      registration.with_lock do
        line = "₹#{ActiveSupport::NumberHelper.number_to_delimited(amount_paise / 100)} paid online on #{Time.current.strftime("%d %b %Y")} (#{payment_id})"
        registration.update!(
          amount_paise: registration.amount_paise + amount_paise,
          notes: [ registration.notes.presence, line ].compact.join("\n")
        )
      end
      RegistrationMailer.balance_received(registration, self).deliver_later if registration.email.present?
    end
  end
end
