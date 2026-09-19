class CreateBalancePayments < ActiveRecord::Migration[8.1]
  def change
    create_table :balance_payments do |t|
      t.references :registration, null: false, foreign_key: true
      t.integer :amount_paise, null: false
      t.string :razorpay_order_id
      t.string :razorpay_payment_id
      t.string :status, null: false, default: "pending"
      t.datetime :paid_at

      t.timestamps
    end
    add_index :balance_payments, :razorpay_order_id, unique: true
  end
end
