class CreateStaffApplications < ActiveRecord::Migration[8.1]
  def change
    create_table :staff_applications do |t|
      t.string :name, null: false
      t.string :phone, null: false
      t.string :email
      t.string :city
      t.string :role, null: false
      t.integer :years_experience
      t.string :current_work
      t.text :skills
      t.string :expected_salary
      t.string :portfolio_url
      t.text :about
      t.string :status, null: false, default: "received"

      t.timestamps
    end
    add_index :staff_applications, :role
    add_index :staff_applications, :status
  end
end
