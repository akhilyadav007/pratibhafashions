# Singleton row holding site-wide on/off switches (maintenance mode,
# hosting-expired lockout). Always use .current rather than .new/.find,
# so there's never more than one row to get out of sync.
class SiteSetting < ApplicationRecord
  def self.current
    first_or_create!
  end

  validates :staff_fee_paise, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 1_000_000 }

  def staff_fee_rupees
    staff_fee_paise.to_i / 100
  end
end
