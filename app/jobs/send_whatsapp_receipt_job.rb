class SendWhatsappReceiptJob < ApplicationJob
  queue_as :default

  def perform(registration_id)
    registration = Registration.find(registration_id)
    WhatsappReceiptSender.send(registration)
  end
end
