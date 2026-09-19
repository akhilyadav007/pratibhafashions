class Registration < ApplicationRecord
  EXPERIENCE_LEVELS = [
    "Bilkul beginner",
    "Home tailor — basic aata hai",
    "Boutique ya brand start karna hai"
  ].freeze

  PREFERRED_SLOTS = [
    "Morning (10 am – 12 pm)",
    "Afternoon (1 pm – 3 pm)"
  ].freeze

  belongs_to :batch
  has_many :balance_payments, dependent: :destroy

  enum :status, { pending: "pending", paid: "paid", failed: "failed", cancelled: "cancelled" },
       default: "pending", validate: true

  before_validation :normalize_phone

  validates :name, presence: true, length: { minimum: 3 }
  validates :phone, presence: true, format: { with: /\A[0-9]{10}\z/, message: "must be exactly 10 digits" }
  validates :amount_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :receipt, presence: true, uniqueness: true
  validates :razorpay_order_id, uniqueness: true, allow_nil: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validate :phone_has_no_conflict, on: :create

  scope :recent_first, -> { order(created_at: :desc) }

  before_save :set_paid_at

  def self.generate_receipt
    loop do
      candidate = "PFD-#{SecureRandom.hex(4).upcase}"
      break candidate unless exists?(receipt: candidate)
    end
  end

  def balance_due_paise
    batch.fees_paise - amount_paise
  end

  # First half of what's owed, in whole rupees - offered once so the
  # balance can be paid in two parts. Nil when there's nothing sensible
  # to split (nothing due, or a part-payment was already made online).
  def installment_paise
    due = balance_due_paise
    return nil if due < 200 || balance_payments.paid.exists?

    ((due / 2.0) / 100).ceil * 100
  end

  # What this phone still owes across all its paid registrations (any
  # batch). Balance is collected in person at the first class and marked
  # received in the admin panel, which brings this back to zero.
  def self.outstanding_balance_paise(phone)
    paid.where(phone: phone).includes(:batch).sum { |r| [ r.balance_due_paise, 0 ].max }
  end

  # Called from both the browser's verify call and the payment.captured
  # webhook — either can arrive first, and the webhook is retried by
  # Razorpay, so this must be a no-op once already paid. Locks the row
  # so a concurrent verify + webhook can't both slip past the check.
  def mark_paid!(payment_id)
    with_lock do
      next if paid?
      update!(status: "paid", razorpay_payment_id: payment_id)
      RegistrationMailer.confirmation(self).deliver_later if email.present?
      NotifyPratibhaJob.perform_later(id)
      SendWhatsappReceiptJob.perform_later(id)
    end
  end

  private

  def normalize_phone
    self.phone = phone.to_s.gsub(/\D/, "")
  end

  # A failed or abandoned attempt never blocks - only *paid* registrations
  # count. A phone that still owes a balance can't register again (for any
  # batch) until it's cleared; once cleared it can join new batches freely,
  # though the same batch twice is still refused. Only checked on create,
  # so admin editing an existing row never trips this.
  def phone_has_no_conflict
    return if phone.blank?

    due = Registration.outstanding_balance_paise(phone)
    if due > 0
      errors.add(:phone, "has ₹#{ActiveSupport::NumberHelper.number_to_delimited(due / 100)} balance due from an earlier registration")
    elsif batch_id.present? && Registration.where(batch_id: batch_id, phone: phone, status: "paid").exists?
      errors.add(:phone, "is already registered and paid for this batch")
    end
  end

  # Covers both the online path (mark_paid!) and a manual admin entry
  # created with status "paid" directly — either way, the first time a
  # row is paid gets stamped, and later status changes don't touch it.
  def set_paid_at
    self.paid_at ||= Time.current if paid?
  end
end
