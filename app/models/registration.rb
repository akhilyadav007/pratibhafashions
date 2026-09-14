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

  scope :recent_first, -> { order(created_at: :desc) }

  def balance_due_paise
    batch.fees_paise - amount_paise
  end

  private

  def normalize_phone
    self.phone = phone.to_s.gsub(/\D/, "")
  end
end
