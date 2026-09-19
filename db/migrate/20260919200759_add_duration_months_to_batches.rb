class AddDurationMonthsToBatches < ActiveRecord::Migration[8.1]
  def change
    add_column :batches, :duration_months, :integer, null: false, default: 3
  end
end
