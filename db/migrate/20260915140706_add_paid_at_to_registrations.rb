class AddPaidAtToRegistrations < ActiveRecord::Migration[8.1]
  def change
    add_column :registrations, :paid_at, :datetime
  end
end
