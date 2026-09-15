# Notifies Pratibha (WhatsApp/SMS) when something needs her attention —
# currently just a paid registration. The provider is swappable: set
# Rails.application.config.x.notifier_adapter to a different adapter
# object (anything responding to #send_message(to:, body:)) once a
# real WhatsApp/SMS provider is chosen. Defaults to logging.
class PratibhaNotifier
  PHONE = "8839164902"

  def self.notify(body)
    adapter.send_message(to: PHONE, body: body)
  end

  def self.adapter
    Rails.application.config.x.notifier_adapter
  end
end
