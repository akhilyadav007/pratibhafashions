class StaffApplication < ApplicationRecord
  ROLES = [
    "Beginner / trainee (shuru karna hai abhi)",
    "Tailor",
    "Master cutter",
    "Pattern maker",
    "Embroidery karigar",
    "Fitting assistant",
    "Assistant designer",
    "Boutique help",
    "Instructor",
    "Social media / marketing help",
    "Other"
  ].freeze

  enum :status, { received: "received", shortlisted: "shortlisted", rejected: "rejected", hired: "hired" },
       default: "received", validate: true

  # The registration fee is separate from the hiring status above, so it
  # has its own column. "not_required" covers a fee of ₹0 and applications
  # made before the fee existed.
  enum :payment_status, { not_required: "not_required", pending: "pending", paid: "paid", failed: "failed" },
       prefix: :payment, default: "not_required", validate: true

  before_validation :normalize_phone

  validates :name, presence: true, length: { minimum: 3 }
  validates :phone, presence: true, format: { with: /\A[0-9]{10}\z/, message: "must be exactly 10 digits" }
  validates :role, presence: true, inclusion: { in: ROLES }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  scope :recent_first, -> { order(created_at: :desc) }

  # Sets the fee from the admin's current setting. A fee of ₹0 means no
  # payment step at all.
  def self.build_with_fee(attrs)
    fee = SiteSetting.current.staff_fee_paise.to_i
    new(attrs).tap do |app|
      app.fee_paise = fee
      app.payment_status = fee.positive? ? "pending" : "not_required"
      app.receipt = generate_receipt if fee.positive?
    end
  end

  def self.generate_receipt
    loop do
      candidate = "PFS-#{SecureRandom.hex(4).upcase}"
      break candidate unless exists?(receipt: candidate)
    end
  end

  def fee_required?
    fee_paise.to_i.positive?
  end

  def fee_rupees
    fee_paise.to_i / 100
  end

  # RazorpayPaymentVerification works with any "payable": it compares the
  # captured amount with amount_paise and checks paid?.
  def amount_paise
    fee_paise
  end

  def paid?
    payment_paid?
  end

  # Called by the browser callback and by the webhook; Razorpay can deliver
  # both, in any order, so this must be safe to run twice.
  def mark_paid!(payment_id)
    with_lock do
      next if payment_paid?

      update!(payment_status: "paid", razorpay_payment_id: payment_id, paid_at: Time.current)
      StaffApplicationMailer.new_application(self).deliver_later
    end
  end

  def mark_payment_failed!
    update!(payment_status: "failed") unless payment_paid?
  end

  private

  def normalize_phone
    self.phone = phone.to_s.gsub(/\D/, "")
  end
end
