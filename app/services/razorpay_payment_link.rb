# Bypasses Razorpay::PaymentLink.create (from the razorpay gem), which
# sends the request body form-encoded and gets rejected by Razorpay's API
# with a confusing "amount should be a whole number" error even for a
# valid integer amount - confirmed directly against the live API. A raw
# JSON POST works correctly, so that's what this does instead.
class RazorpayPaymentLink
  API_URL = "https://api.razorpay.com/v1/payment_links"

  def self.create(amount:, description:, reference_id:, callback_url:, name: nil, phone: nil)
    key_id = Rails.application.credentials.dig(:razorpay, :key_id)
    key_secret = Rails.application.credentials.dig(:razorpay, :key_secret)

    uri = URI(API_URL)
    request = Net::HTTP::Post.new(uri)
    request.basic_auth(key_id, key_secret)
    request["Content-Type"] = "application/json"
    request.body = {
      amount: amount,
      currency: "INR",
      description: description,
      reference_id: reference_id,
      callback_url: callback_url,
      callback_method: "get",
      customer: { name: name, contact: phone.present? ? "+91#{phone}" : nil }.compact,
      notify: { sms: false, email: false },
      reminder_enable: false
    }.to_json

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 15) { |http| http.request(request) }
    body = JSON.parse(response.body)
    raise Razorpay::Error.new, (body.dig("error", "description") || "payment link creation failed") unless response.code == "200"
    body
  end
end
