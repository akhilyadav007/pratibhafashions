# The WhatsApp/SMS provider hasn't been chosen yet, so every environment
# logs instead of sending. Swap this for a real adapter before launch —
# see app/services/notifiers/log_adapter.rb for the interface to implement.
#
# Wrapped in to_prepare (not run at the top level) because it references
# an autoloaded app/ constant — Zeitwerk isn't guaranteed ready yet while
# config/initializers/* files are loading.
Rails.application.config.to_prepare do
  Rails.application.config.x.notifier_adapter = Notifiers::LogAdapter.new
end
