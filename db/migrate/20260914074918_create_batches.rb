class CreateBatches < ActiveRecord::Migration[8.1]
  def change
    create_table :batches do |t|
      t.string :name, null: false
      t.date :starts_on, null: false
      t.integer :seat_limit, null: false
      t.integer :fees_paise, null: false
      t.integer :booking_paise, null: false
      t.boolean :active, null: false, default: true

      t.timestamps
    end
  end
end
