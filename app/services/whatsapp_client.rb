require "net/http"
require "json"

# Thin wrapper around Meta's WhatsApp Cloud API (graph.facebook.com) —
# no BSP subscription needed, just a Meta Business Manager + WhatsApp
# Business Account and a phone number registered to it.
#
# WhatsApp does not allow free-form business-initiated messages: the
# text has to be a pre-approved template with named placeholders
# ({{student_name}}, {{receipt_code}}, ...) — Meta's template editor no
# longer accepts numbered {{1}}, {{2}} placeholders for new templates.
# `params` here is a Hash of placeholder name => value; each becomes a
# body parameter tagged with that name via `parameter_name`, which is
# what the Cloud API needs to fill a named-variable template correctly.
#
# document_url/document_filename fill the template's header, if it has
# one configured as a Document header in Meta Business Manager — Meta
# fetches the file from that URL itself at send time (no upload step
# here). Omit both if the approved template has no document header.
#
# Credentials needed (bin/rails credentials:edit):
#   whatsapp:
#     phone_number_id: "123456789012345"   # from Meta, not the phone number itself
#     access_token: "EAAxxxxxxxxxxxxx"     # a permanent System User token
#
# Until both are present, every call logs and returns false rather than
# raising — same "boots fine, just doesn't send yet" pattern as Razorpay
# and the email notifier.
class WhatsappClient
  API_VERSION = "v21.0"

  def self.send_template(to:, template:, language:, params:, document_url: nil, document_filename: nil)
    phone_number_id = Rails.application.credentials.dig(:whatsapp, :phone_number_id)
    access_token = Rails.application.credentials.dig(:whatsapp, :access_token)

    unless phone_number_id.present? && access_token.present?
      Rails.logger.info("[WhatsApp] not configured — would send template=#{template} to=#{to} params=#{params}")
      return false
    end

    components = [
      {
        type: "body",
        parameters: params.map { |name, value| { type: "text", parameter_name: name.to_s, text: value.to_s } }
      }
    ]

    if document_url.present?
      components.unshift(
        type: "header",
        parameters: [ { type: "document", document: { link: document_url, filename: document_filename } } ]
      )
    end

    uri = URI("https://graph.facebook.com/#{API_VERSION}/#{phone_number_id}/messages")
    body = {
      messaging_product: "whatsapp",
      to: "91#{to}",
      type: "template",
      template: {
        name: template,
        language: { code: language },
        components: components
      }
    }

    request = Net::HTTP::Post.new(uri)
    request["Authorization"] = "Bearer #{access_token}"
    request["Content-Type"] = "application/json"
    request.body = body.to_json

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }

    if response.is_a?(Net::HTTPSuccess)
      true
    else
      Rails.logger.error("[WhatsApp] send failed: #{response.code} #{response.body}")
      false
    end
  rescue StandardError => e
    Rails.logger.error("[WhatsApp] send raised: #{e.class} #{e.message}")
    false
  end
end
