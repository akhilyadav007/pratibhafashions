module Notifiers
  # Default adapter — logs instead of sending. Swap PratibhaNotifier's
  # adapter for a real WhatsApp/SMS provider (Gupshup, Twilio, etc.)
  # in config/initializers/notifier.rb once one is chosen.
  class LogAdapter
    def send_message(to:, body:)
      Rails.logger.info("[Notifier] to=#{to} body=#{body}")
    end
  end
end
