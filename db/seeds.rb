# This file seeds the November batch and the one admin account.
# Safe to run more than once — everything is find_or_create/upsert.

# The placeholder set for local development in config/credentials.yml.enc.
# If this is still the value in production, nobody has followed the
# go-live checklist yet — refuse to seed anything rather than launch with it.
PLACEHOLDER_ADMIN_PASSWORD = "change-me-before-launch-123"

admin_password_precheck = Rails.application.credentials.dig(:admin, :password)
if Rails.env.production? && admin_password_precheck == PLACEHOLDER_ADMIN_PASSWORD
  raise "Refusing to seed in production: config/credentials.yml.enc still has " \
        "the placeholder admin password. Run `bin/rails credentials:edit` and " \
        "set a real :admin, :password before deploying."
end

Batch.find_or_create_by!(name: "November 2026") do |b|
  b.starts_on     = Date.new(2026, 11, 2)
  b.seat_limit    = 50
  b.fees_paise    = 1_000_000  # ₹10,000
  b.booking_paise = 200_000    # ₹2,000
  b.active        = true
end

admin_email    = Rails.application.credentials.dig(:admin, :email)
admin_password = admin_password_precheck

if admin_email && admin_password
  admin = AdminUser.find_or_initialize_by(email: admin_email)
  admin.name = "Pratibha Yadav" if admin.name.blank?
  admin.password = admin_password if admin.new_record?
  admin.save!
  puts "Seeded admin user: #{admin.email}"
else
  puts "Skipped admin seed — set credentials :admin, :email and :admin, :password first (bin/rails credentials:edit)."
end

# Class timings for the registration dropdown - only morning is running.
[ [ "Morning (10 am – 12 pm)", true, 1 ], [ "Afternoon (1 pm – 3 pm)", false, 2 ] ].each do |label, active, position|
  ClassSlot.find_or_create_by!(label: label) { |s| s.active = active; s.position = position }
end
