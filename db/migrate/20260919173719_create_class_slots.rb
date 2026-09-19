class CreateClassSlots < ActiveRecord::Migration[8.1]
  def up
    create_table :class_slots do |t|
      t.string :label, null: false
      t.boolean :active, null: false, default: true
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :class_slots, :label, unique: true

    # Only the morning batch is running for now; the afternoon slot is
    # kept but switched off, ready to enable from the admin panel.
    execute <<~SQL
      INSERT INTO class_slots (label, active, position, created_at, updated_at) VALUES
        ('Morning (10 am – 12 pm)', TRUE, 1, NOW(), NOW()),
        ('Afternoon (1 pm – 3 pm)', FALSE, 2, NOW(), NOW())
    SQL
  end

  def down
    drop_table :class_slots
  end
end
