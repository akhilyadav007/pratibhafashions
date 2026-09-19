require "test_helper"

class BalancePaymentTest < ActiveSupport::TestCase
  setup { @registration = registrations(:paid_one) } # paid 2,000 of 10,000

  test "mark_paid! adds the amount to what the registration has paid and notes it" do
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_bp1")

    payment.mark_paid!("pay_bp1")

    assert payment.reload.paid?
    assert_equal "pay_bp1", payment.razorpay_payment_id
    assert_equal 600_000, @registration.reload.amount_paise
    assert_match "₹4,000 paid online", @registration.notes
    assert_match "pay_bp1", @registration.notes
  end

  test "mark_paid! is idempotent - a replayed webhook doesn't add the amount twice" do
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_bp2")

    payment.mark_paid!("pay_bp2")
    payment.mark_paid!("pay_bp2")

    assert_equal 600_000, @registration.reload.amount_paise
  end

  test "paying the full balance clears it so the phone is free to register again" do
    payment = @registration.balance_payments.create!(amount_paise: 800_000, razorpay_order_id: "order_bp3")
    payment.mark_paid!("pay_bp3")

    assert_equal 0, @registration.reload.balance_due_paise
    assert_equal 0, Registration.outstanding_balance_paise(@registration.phone)
  end

  test "emails the updated receipt when the student gave an email" do
    @registration.update!(email: "student@example.com")
    payment = @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "order_bp4")

    assert_enqueued_jobs 1, only: ActionMailer::MailDeliveryJob do
      payment.mark_paid!("pay_bp4")
    end
  end

  test "installment is half the balance, offered once" do
    assert_equal 400_000, @registration.installment_paise # half of 8,000

    @registration.balance_payments.create!(amount_paise: 400_000, razorpay_order_id: "o5").mark_paid!("p5")

    assert_nil @registration.reload.installment_paise # remaining 4,000 is paid in full
  end

  test "no installment is offered when there's nothing meaningful to split" do
    @registration.update!(amount_paise: @registration.batch.fees_paise - 100) # ₹1 left
    assert_nil @registration.installment_paise
  end
end
