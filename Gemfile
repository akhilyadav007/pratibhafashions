source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.3"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Pin below 3.0. json 3.0.2 changed JSON.parse to keyword-only args
# (def parse(source, on_load: nil, ..., **options)), but Rails 8.1.3.1's
# ActiveSupport::JSON.decode calls `::JSON.parse(json, options)` with a
# positional hash — every request touching the session 500s with
# "wrong number of arguments (given 2, expected 1)". Revisit this pin
# once a Rails release calls JSON.parse with **options instead.
gem "json", "~> 2.9"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache and Active Job
gem "solid_cache"
gem "solid_queue"
gem "razorpay"

# Renders the registration PDF receipt (emailed and linked from the
# WhatsApp receipt). Pure-Ruby, no native deps or headless-browser
# binary to install — this box is RAM-constrained, so a Puppeteer/
# wkhtmltopdf-based renderer would be the wrong tradeoff here.
gem "prawn"
gem "prawn-table"
gem "matrix" # prawn needs this; Ruby 3.1+ dropped it from stdlib

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Pin below 6.0. Minitest 6 removed minitest/mock (Object#stub, MiniTest::Mock)
  # entirely — no replacement shipped in core. The test suite stubs Razorpay's
  # API (Order.create, Payment.fetch, Utility.verify_*) rather than hitting the
  # real service, which needs that API. Revisit if minitest 6 gains an
  # equivalent, or split mocking into a separate gem again.
  gem "minitest", "~> 5.25"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Deploy to a VPS via Docker in a couple of commands — Rails 8's own
  # default deploy tool, skipped in phase 1 ("keep it boring, no Docker
  # yet"). Adding it back now specifically to fulfill that deployment
  # request. Deploy-time CLI only, not needed at runtime.
  gem "kamal", require: false
end
