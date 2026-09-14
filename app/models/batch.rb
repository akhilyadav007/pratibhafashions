class Batch < ApplicationRecord
  has_many :registrations

  validates :name, presence: true
  validates :starts_on, presence: true
  validates :seat_limit, numericality: { only_integer: true, greater_than: 0 }
  validates :fees_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :booking_paise, numericality: { only_integer: true, greater_than: 0 }

  scope :active, -> { where(active: true) }

  def paid_seats_count
    registrations.where(status: "paid").count
  end

  def seats_left
    [ seat_limit - paid_seats_count, 0 ].max
  end

  def full?
    seats_left <= 0
  end
end
