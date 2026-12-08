class Batch < ApplicationRecord
  has_many :registrations

  validates :name, presence: true
  validates :starts_on, presence: true
  validates :seat_limit, numericality: { only_integer: true, greater_than: 0 }
  validates :fees_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :booking_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :duration_months, numericality: { only_integer: true, in: 1..24 }

  scope :active, -> { where(active: true) }

  # Every batch taking registrations, soonest first. Several can be open
  # at once, so people can book a future batch while one is running.
  scope :open_for_registration, -> { active.order(:starts_on, :id) }

  # The batch the course page leads with: the next one that hasn't
  # started yet and still has seats, else any open batch with seats,
  # else the first open batch (shown as full).
  def self.featured(batches = open_for_registration.to_a)
    batches.find { |b| !b.full? && b.starts_on >= Date.current } ||
      batches.find { |b| !b.full? } ||
      batches.first
  end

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

  # Opens this batch for registration. Other open batches stay open:
  # visitors pick their batch from a list on the course page.
  def activate!
    update!(active: true)
  end

  def deactivate!
    update!(active: false)
  end

  def open_for_registration?
    active? && !full?
  end

  # e.g. "November 2026 · starts 2 Nov · 12 seats left" for the dropdown.
  def option_label
    seats = full? ? "Full" : "#{seats_left} #{"seat".pluralize(seats_left)} left"
    "#{name} · starts #{starts_on.strftime("%-d %b %Y")} · #{seats}"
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
