# This file seeds the November batch and the one admin account.
# Safe to run more than once — everything is find_or_create/upsert.

Batch.find_or_create_by!(name: "November 2026") do |b|
  b.starts_on     = Date.new(2026, 11, 2)
  b.seat_limit    = 50
  b.fees_paise    = 1_000_000  # ₹10,000
  b.booking_paise = 200_000    # ₹2,000
  b.active        = true
end

admin_email    = Rails.application.credentials.dig(:admin, :email)
admin_password = Rails.application.credentials.dig(:admin, :password)

if admin_email && admin_password
  admin = AdminUser.find_or_initialize_by(email: admin_email)
  admin.name = "Pratibha Yadav" if admin.name.blank?
  admin.password = admin_password if admin.new_record?
  admin.save!
  puts "Seeded admin user: #{admin.email}"
else
  puts "Skipped admin seed — set credentials :admin, :email and :admin, :password first (bin/rails credentials:edit)."
end
