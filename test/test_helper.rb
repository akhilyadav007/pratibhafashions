ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper
    include ActionMailer::TestHelper

    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # rate_limit binds its `store:` default (cache_store) once, when each
    # controller class loads — not per request — so tests that exercise
    # rate limiting share one counter across the whole run within a
    # parallel worker unless it's cleared between tests.
    setup { Rails.cache.clear }

    # Matches the plaintext behind admin_users.yml's password_digest.
    ADMIN_PASSWORD = "password123"

    def sign_in_as(admin_user)
      post admin_session_path, params: { email: admin_user.email, password: ADMIN_PASSWORD }
    end
  end
end
