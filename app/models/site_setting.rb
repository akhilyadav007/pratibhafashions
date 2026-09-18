# Singleton row holding site-wide on/off switches (maintenance mode,
# hosting-expired lockout). Always use .current rather than .new/.find,
# so there's never more than one row to get out of sync.
class SiteSetting < ApplicationRecord
  def self.current
    first_or_create!
  end
end
