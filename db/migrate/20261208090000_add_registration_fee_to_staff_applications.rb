# Staff applicants now pay a small registration fee online (Razorpay
# Payment Link), set by the admin. Existing applications predate the fee,
# so they default to "not_required" rather than looking unpaid.
class AddRegistrationFeeToStaffApplications < ActiveRecord::Migration[8.1]
  def change
    add_column :site_settings, :staff_fee_paise, :integer, null: false, default: 10_000

    change_table :staff_applications, bulk: true do |t|
      t.integer :fee_paise, null: false, default: 0
      t.string :payment_status, null: false, default: "not_required"
      t.string :receipt
      t.string :razorpay_payment_link_id
      t.string :razorpay_payment_link_url
      t.string :razorpay_payment_id
      t.datetime :paid_at
    end
    add_index :staff_applications, :receipt, unique: true
    add_index :staff_applications, :razorpay_payment_link_id, unique: true
    add_index :staff_applications, :payment_status
  end
end
