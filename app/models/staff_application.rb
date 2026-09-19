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

  before_validation :normalize_phone

  validates :name, presence: true, length: { minimum: 3 }
  validates :phone, presence: true, format: { with: /\A[0-9]{10}\z/, message: "must be exactly 10 digits" }
  validates :role, presence: true, inclusion: { in: ROLES }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  scope :recent_first, -> { order(created_at: :desc) }

  private

  def normalize_phone
    self.phone = phone.to_s.gsub(/\D/, "")
  end
end
