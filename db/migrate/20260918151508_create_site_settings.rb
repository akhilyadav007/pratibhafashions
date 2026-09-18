class CreateSiteSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :site_settings do |t|
      t.boolean :maintenance_mode, default: false, null: false
      t.boolean :hosting_expired, default: false, null: false

      t.timestamps
    end
  end
end
