class Registration < ApplicationRecord
  EXPERIENCE_LEVELS = [
    "Bilkul beginner",
    "Home tailor — basic aata hai",
    "Boutique ya brand start karna hai"
  ].freeze

  PREFERRED_SLOTS = [
    "Morning (10 am – 1 pm)",
    "Afternoon (2 pm – 5 pm)",
    "Evening (5 pm – 8 pm)"
  ].freeze

  belongs_to :batch

  enum :status, { pending: "pending", paid: "paid", failed: "failed", cancelled: "cancelled" },
       default: "pending", validate: true

  before_validation :normalize_phone

  validates :name, presence: true, length: { minimum: 3 }
  validates :phone, presence: true, format: { with: /\A[0-9]{10}\z/, message: "must be exactly 10 digits" }
  validates :amount_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :receipt, presence: true, uniqueness: true
  validates :razorpay_order_id, uniqueness: true, allow_nil: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validate :phone_not_already_paid_for_batch, on: :create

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

  # A failed or abandoned attempt shouldn't lock someone out of retrying
  # with the same phone — only an already-*paid* seat for this batch
  # counts as "already registered". Only checked on create, so admin
  # editing an existing row (e.g. changing status) never trips this.
  def phone_not_already_paid_for_batch
    return if batch_id.blank? || phone.blank?

    if Registration.where(batch_id: batch_id, phone: phone, status: "paid").exists?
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
