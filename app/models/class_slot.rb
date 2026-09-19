# A class timing offered in the registration form's "Preferred class
# time" dropdown. Enabled/disabled (and added) from the admin panel;
# disabling hides it from new registrations without touching existing ones.
class ClassSlot < ApplicationRecord
  validates :label, presence: true, uniqueness: true

  scope :active, -> { where(active: true) }
  scope :in_order, -> { order(:position, :id) }

  def self.active_labels
    active.in_order.pluck(:label)
  end

  # Every timing that's ever been offered, for admin filters and forms
  # (a disabled slot still exists on old registrations).
  def self.all_labels
    in_order.pluck(:label)
  end
end
