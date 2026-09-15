class NotifyPratibhaJob < ApplicationJob
  queue_as :default

  def perform(registration_id)
    registration = Registration.find(registration_id)
    PratibhaNotifier.notify(
      "Naya paid registration: #{registration.name} · #{registration.phone} · " \
      "#{registration.preferred_slot} · Receipt #{registration.receipt}"
    )
  end
end
