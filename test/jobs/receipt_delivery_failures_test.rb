require "test_helper"
require "ostruct"

# A student with no email, or a phone number that isn't on WhatsApp, must
# still end up with a paid seat and no errors - delivery is best-effort
# and happens after the payment is already saved.
class ReceiptDeliveryFailuresTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @registration = registrations(:pending_one)
    @registration.update!(email: nil, razorpay_payment_link_id: "plink_nodelivery")
  end

  test "no email and WhatsApp rejects the number (not on WhatsApp): still paid, no errors, no email" do
    rejection = Net::HTTPBadRequest.new("1.1", "400", "Bad Request")
    rejection.stub :body, '{"error":{"code":131026,"message":"Message undeliverable"}}' do
      with_whatsapp_configured do
        Net::HTTP.stub :start, rejection, fake_http do
          assert_nothing_raised do
            perform_enqueued_jobs { @registration.mark_paid!("pay_nodelivery") }
          end
        end
      end
    end

    assert @registration.reload.paid?
    assert_equal 0, ActionMailer::Base.deliveries.size, "no email address, so nothing to send"
  end

  test "no email and the WhatsApp request itself blows up: still paid, no errors" do
    with_whatsapp_configured do
      Net::HTTP.stub :start, ->(*) { raise SocketError, "no route to host" } do
        assert_nothing_raised do
          perform_enqueued_jobs { @registration.mark_paid!("pay_neterr") }
        end
      end
    end

    assert @registration.reload.paid?
  end

  test "a blank-string email (what an empty form field sends) is treated as no email" do
    @registration.update!(email: "")

    assert_no_enqueued_jobs only: ActionMailer::MailDeliveryJob do
      @registration.mark_paid!("pay_blankemail")
    end
    assert @registration.reload.paid?
  end

  test "a balance payment for a student with no email and no WhatsApp also just succeeds" do
    paid = registrations(:paid_one)
    paid.update!(email: nil)
    payment = paid.balance_payments.create!(amount_paise: 400_000, razorpay_payment_link_id: "plink_bal_nodelivery")

    assert_no_enqueued_jobs only: ActionMailer::MailDeliveryJob do
      payment.mark_paid!("pay_bal_nodelivery")
    end
    assert payment.reload.paid?
    assert_equal 600_000, paid.reload.amount_paise
  end

  test "the payment callback still succeeds for a student with no email" do
    Razorpay::Utility.stub :verify_payment_link_signature, true do
      Razorpay::Payment.stub :fetch, OpenStruct.new(id: "pay_api_nodelivery", status: "captured", amount: @registration.amount_paise) do
        with_whatsapp_configured do
          Net::HTTP.stub :start, ->(*) { raise SocketError, "down" } do
            integration = ActionDispatch::Integration::Session.new(Rails.application)
            integration.get "/payment-callback/registration/#{@registration.id}", params: {
              razorpay_payment_link_id: "plink_nodelivery", razorpay_payment_link_reference_id: @registration.receipt,
              razorpay_payment_link_status: "paid", razorpay_payment_id: "pay_api_nodelivery", razorpay_signature: "sig"
            }
            assert_equal 302, integration.response.status
          end
        end
      end
    end
    assert @registration.reload.paid?
  end

  private

  def with_whatsapp_configured
    config = { phone_number_id: "123456789", access_token: "test-token" }
    Rails.application.credentials.stub :dig, ->(*keys) { keys.first == :whatsapp ? config[keys.second] : nil } do
      yield
    end
  end

  def fake_http
    Object.new.tap { |o| o.define_singleton_method(:request) { |*| nil } }
  end
end
