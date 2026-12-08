# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_08_090000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "admin_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "name", null: false
    t.string "password_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
  end

  create_table "balance_payments", force: :cascade do |t|
    t.integer "amount_paise", null: false
    t.datetime "created_at", null: false
    t.datetime "paid_at"
    t.string "razorpay_order_id"
    t.string "razorpay_payment_id"
    t.string "razorpay_payment_link_id"
    t.bigint "registration_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["razorpay_order_id"], name: "index_balance_payments_on_razorpay_order_id", unique: true
    t.index ["razorpay_payment_link_id"], name: "index_balance_payments_on_razorpay_payment_link_id", unique: true
    t.index ["registration_id"], name: "index_balance_payments_on_registration_id"
  end

  create_table "batches", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "booking_paise", null: false
    t.datetime "created_at", null: false
    t.integer "duration_months", default: 3, null: false
    t.integer "fees_paise", null: false
    t.string "name", null: false
    t.integer "seat_limit", null: false
    t.date "starts_on", null: false
    t.datetime "updated_at", null: false
  end

  create_table "class_slots", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["label"], name: "index_class_slots_on_label", unique: true
  end

  create_table "registrations", force: :cascade do |t|
    t.integer "amount_paise", null: false
    t.bigint "batch_id", null: false
    t.string "city"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "experience_level"
    t.string "name", null: false
    t.text "notes"
    t.datetime "paid_at"
    t.string "phone", null: false
    t.string "preferred_slot"
    t.string "razorpay_order_id"
    t.string "razorpay_payment_id"
    t.string "razorpay_payment_link_id"
    t.string "receipt", null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id"], name: "index_registrations_on_batch_id"
    t.index ["phone"], name: "index_registrations_on_phone"
    t.index ["razorpay_order_id"], name: "index_registrations_on_razorpay_order_id", unique: true
    t.index ["razorpay_payment_link_id"], name: "index_registrations_on_razorpay_payment_link_id", unique: true
    t.index ["receipt"], name: "index_registrations_on_receipt", unique: true
    t.index ["status"], name: "index_registrations_on_status"
  end

  create_table "site_settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "hosting_expired", default: false, null: false
    t.boolean "maintenance_mode", default: false, null: false
    t.integer "staff_fee_paise", default: 10000, null: false
    t.datetime "updated_at", null: false
  end

  create_table "staff_applications", force: :cascade do |t|
    t.text "about"
    t.string "city"
    t.datetime "created_at", null: false
    t.string "current_work"
    t.string "email"
    t.string "expected_salary"
    t.integer "fee_paise", default: 0, null: false
    t.string "name", null: false
    t.datetime "paid_at"
    t.string "payment_status", default: "not_required", null: false
    t.string "phone", null: false
    t.string "portfolio_url"
    t.string "razorpay_payment_id"
    t.string "razorpay_payment_link_id"
    t.string "razorpay_payment_link_url"
    t.string "receipt"
    t.string "role", null: false
    t.text "skills"
    t.string "status", default: "received", null: false
    t.datetime "updated_at", null: false
    t.integer "years_experience"
    t.index ["payment_status"], name: "index_staff_applications_on_payment_status"
    t.index ["razorpay_payment_link_id"], name: "index_staff_applications_on_razorpay_payment_link_id", unique: true
    t.index ["receipt"], name: "index_staff_applications_on_receipt", unique: true
    t.index ["role"], name: "index_staff_applications_on_role"
    t.index ["status"], name: "index_staff_applications_on_status"
  end

  add_foreign_key "balance_payments", "registrations"
  add_foreign_key "registrations", "batches"
end
