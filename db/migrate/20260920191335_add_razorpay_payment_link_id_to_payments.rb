class AddRazorpayPaymentLinkIdToPayments < ActiveRecord::Migration[8.1]
  def change
    add_column :registrations, :razorpay_payment_link_id, :string
    add_column :balance_payments, :razorpay_payment_link_id, :string
    add_index :registrations, :razorpay_payment_link_id, unique: true
    add_index :balance_payments, :razorpay_payment_link_id, unique: true
  end
end
