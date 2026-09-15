require "test_helper"

class WhatsappClientTest < ActiveSupport::TestCase
  test "returns false without raising when credentials are not configured" do
    result = WhatsappClient.send_template(
      to: "9876543210", template: "registration_receipt", language: "en", params: [ "a" ]
    )
    assert_equal false, result
  end

  test "posts to the Graph API and returns true on success when configured" do
    with_whatsapp_credentials do
      # WhatsappClient calls Net::HTTP.start(...) { |http| http.request(request) } —
      # Minitest's stub still invokes that block (with no args unless told
      # otherwise), so the fake http double just needs a harmless #request
      # that won't raise. The block's own return value is discarded either
      # way; what matters is the stub's own return value below.
      Net::HTTP.stub :start, Net::HTTPOK.new("1.1", "200", "OK"), fake_http do
        result = WhatsappClient.send_template(
          to: "9876543210", template: "registration_receipt", language: "en",
          params: [ "Test Student", "PFD-1", "₹2000", "₹8000", "Morning" ]
        )
        assert_equal true, result
      end
    end
  end

  test "returns false without raising when the Graph API rejects the request" do
    with_whatsapp_credentials do
      error_response = Net::HTTPBadRequest.new("1.1", "400", "Bad Request")
      error_response.stub :body, '{"error":"invalid template"}' do
        Net::HTTP.stub :start, error_response, fake_http do
          result = WhatsappClient.send_template(
            to: "9876543210", template: "registration_receipt", language: "en", params: [ "x" ]
          )
          assert_equal false, result
        end
      end
    end
  end

  test "returns false without raising if the request itself blows up" do
    with_whatsapp_credentials do
      Net::HTTP.stub :start, ->(*) { raise SocketError, "no route to host" } do
        result = WhatsappClient.send_template(
          to: "9876543210", template: "registration_receipt", language: "en", params: [ "x" ]
        )
        assert_equal false, result
      end
    end
  end

  private

  def with_whatsapp_credentials
    config = { phone_number_id: "123456789", access_token: "test-token" }
    Rails.application.credentials.stub :dig, ->(*keys) { keys.first == :whatsapp ? config[keys.second] : nil } do
      yield
    end
  end

  def fake_http
    Object.new.tap { |o| o.define_singleton_method(:request) { |*| nil } }
  end
end
