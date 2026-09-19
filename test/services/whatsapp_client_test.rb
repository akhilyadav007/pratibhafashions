require "test_helper"

class WhatsappClientTest < ActiveSupport::TestCase
  test "returns false without raising when credentials are not configured" do
    result = WhatsappClient.send_template(
      to: "9876543210", template: "registration_receipt", language: "en", params: { name: "a" }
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
          params: { student_name: "Test Student", receipt_code: "PFD-1", amount_paid: "₹2000",
                     balance_due: "₹8000", batch_slot: "Morning" }
        )
        assert_equal true, result
      end
    end
  end

  test "tags each body parameter with parameter_name for named-variable templates" do
    with_whatsapp_credentials do
      captured_body = nil
      fake_request = Object.new
      fake_request.define_singleton_method(:body=) { |b| captured_body = b }
      fake_request.define_singleton_method(:[]=) { |*| nil }

      Net::HTTP::Post.stub :new, fake_request do
        Net::HTTP.stub :start, Net::HTTPOK.new("1.1", "200", "OK"), fake_http do
          WhatsappClient.send_template(
            to: "9876543210", template: "registration_receipt", language: "en",
            params: { student_name: "Test Student", receipt_code: "PFD-1" }
          )
        end
      end

      body = JSON.parse(captured_body).dig("template", "components").find { |c| c["type"] == "body" }
      assert_equal(
        [
          { "type" => "text", "parameter_name" => "student_name", "text" => "Test Student" },
          { "type" => "text", "parameter_name" => "receipt_code", "text" => "PFD-1" }
        ],
        body["parameters"]
      )
    end
  end

  test "returns false without raising when the Graph API rejects the request" do
    with_whatsapp_credentials do
      error_response = Net::HTTPBadRequest.new("1.1", "400", "Bad Request")
      error_response.stub :body, '{"error":"invalid template"}' do
        Net::HTTP.stub :start, error_response, fake_http do
          result = WhatsappClient.send_template(
            to: "9876543210", template: "registration_receipt", language: "en", params: { name: "x" }
          )
          assert_equal false, result
        end
      end
    end
  end

  test "includes a document header component when document_url is given" do
    with_whatsapp_credentials do
      captured_body = nil
      fake_request = Object.new
      fake_request.define_singleton_method(:body=) { |b| captured_body = b }
      fake_request.define_singleton_method(:[]=) { |*| nil }

      Net::HTTP::Post.stub :new, fake_request do
        Net::HTTP.stub :start, Net::HTTPOK.new("1.1", "200", "OK"), fake_http do
          WhatsappClient.send_template(
            to: "9876543210", template: "registration_receipt", language: "en",
            params: { name: "x" }, document_url: "https://pratibhafashions.in/receipts/PFD-1",
            document_filename: "receipt-PFD-1.pdf"
          )
        end
      end

      parsed = JSON.parse(captured_body)
      components = parsed.dig("template", "components")
      header = components.find { |c| c["type"] == "header" }
      assert_equal "https://pratibhafashions.in/receipts/PFD-1", header.dig("parameters", 0, "document", "link")
      assert_equal "receipt-PFD-1.pdf", header.dig("parameters", 0, "document", "filename")
    end
  end

  test "omits the header component entirely when no document_url is given" do
    with_whatsapp_credentials do
      captured_body = nil
      fake_request = Object.new
      fake_request.define_singleton_method(:body=) { |b| captured_body = b }
      fake_request.define_singleton_method(:[]=) { |*| nil }

      Net::HTTP::Post.stub :new, fake_request do
        Net::HTTP.stub :start, Net::HTTPOK.new("1.1", "200", "OK"), fake_http do
          WhatsappClient.send_template(
            to: "9876543210", template: "registration_receipt", language: "en", params: { name: "x" }
          )
        end
      end

      components = JSON.parse(captured_body).dig("template", "components")
      assert_nil components.find { |c| c["type"] == "header" }
    end
  end

  test "returns false without raising if the request itself blows up" do
    with_whatsapp_credentials do
      Net::HTTP.stub :start, ->(*) { raise SocketError, "no route to host" } do
        result = WhatsappClient.send_template(
          to: "9876543210", template: "registration_receipt", language: "en", params: { name: "x" }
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
