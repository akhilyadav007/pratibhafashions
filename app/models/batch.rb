class Batch < ApplicationRecord
  has_many :registrations

  validates :name, presence: true
  validates :starts_on, presence: true
  validates :seat_limit, numericality: { only_integer: true, greater_than: 0 }
  validates :fees_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :booking_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :duration_months, numericality: { only_integer: true, in: 1..24 }

  scope :active, -> { where(active: true) }

  # Derived, so editing the start date or duration keeps them in step.
  def ends_on
    starts_on + duration_months.months
  end

  # Money side of a batch, for the admin report. Fees are per batch, so
  # editing this batch's fee changes what everyone in it still owes.
  def total_collected_paise
    registrations.paid.sum(:amount_paise)
  end

  def total_due_paise
    Registration.total_balance_due_paise(registrations.paid.includes(:batch))
  end

  # Only one batch takes registrations at a time: the public form and
  # payment API both use Batch.active.first.
  def activate!
    transaction do
      Batch.where.not(id: id).update_all(active: false)
      update!(active: true)
    end
  end

  # One seat per student (phone number), however many payments they made.
  def paid_seats_count
    registrations.where(status: "paid").distinct.count(:phone)
  end

  def seats_left
    [ seat_limit - paid_seats_count, 0 ].max
  end

  def full?
    seats_left <= 0
  end
end
