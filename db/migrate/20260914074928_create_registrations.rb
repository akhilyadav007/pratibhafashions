class CreateRegistrations < ActiveRecord::Migration[8.1]
  def change
    create_table :registrations do |t|
      t.references :batch, null: false, foreign_key: true
      t.string :name, null: false
      t.string :phone, null: false
      t.string :city
      t.string :experience_level
      t.string :preferred_slot
      t.integer :amount_paise, null: false
      t.string :status, null: false, default: "pending"
      t.string :razorpay_order_id
      t.string :razorpay_payment_id
      t.string :receipt, null: false
      t.text :notes

      t.timestamps
    end
    add_index :registrations, :razorpay_order_id, unique: true
    add_index :registrations, :receipt, unique: true
    add_index :registrations, :phone
    add_index :registrations, :status
  end
end
