require "test_helper"

class RegistrationTest < ActiveSupport::TestCase
  def valid_attributes
    {
      batch: batches(:november),
      name: "Test Student",
      phone: "9876543210",
      amount_paise: 200_000,
      receipt: "PFD-TESTVALID"
    }
  end

  test "fixtures are valid" do
    assert registrations(:paid_one).valid?
    assert registrations(:pending_one).valid?
  end

  test "valid with minimum required attributes" do
    assert Registration.new(valid_attributes).valid?
  end

  test "requires a 10-digit phone" do
    %w[12345 abcdefghij 98765432101 987654321].each do |bad_phone|
      reg = Registration.new(valid_attributes.merge(phone: bad_phone))
      assert_not reg.valid?, "#{bad_phone.inspect} should not be a valid phone"
      assert_includes reg.errors.attribute_names, :phone
    end
  end

  test "normalizes phone by stripping non-digit characters" do
    reg = Registration.new(valid_attributes.merge(phone: "98765 43210"))
    reg.valid?
    assert_equal "9876543210", reg.phone
  end

  test "requires name to be at least 3 characters" do
    reg = Registration.new(valid_attributes.merge(name: "Al"))
    assert_not reg.valid?
    assert_includes reg.errors.attribute_names, :name
  end

  test "requires a positive amount_paise" do
    reg = Registration.new(valid_attributes.merge(amount_paise: 0))
    assert_not reg.valid?
    assert_includes reg.errors.attribute_names, :amount_paise
  end

  test "receipt must be unique" do
    reg = Registration.new(valid_attributes.merge(receipt: registrations(:paid_one).receipt))
    assert_not reg.valid?
    assert_includes reg.errors.attribute_names, :receipt
  end

  test "razorpay_payment_link_id allows multiple nils but not duplicates" do
    assert Registration.new(valid_attributes.merge(receipt: "PFD-A", razorpay_payment_link_id: nil)).valid?
    assert Registration.new(valid_attributes.merge(receipt: "PFD-B", razorpay_payment_link_id: nil)).valid?

    dup = Registration.new(valid_attributes.merge(
      receipt: "PFD-C", razorpay_payment_link_id: registrations(:paid_one).razorpay_payment_link_id
    ))
    assert_not dup.valid?
  end

  test "email is optional but validated when present" do
    assert Registration.new(valid_attributes.merge(email: "")).valid?
    assert Registration.new(valid_attributes.merge(email: "student@example.com")).valid?
    assert_not Registration.new(valid_attributes.merge(email: "not-an-email")).valid?
  end

  test "the same phone can register or pay again - it is never blocked, even with a balance due" do
    paid = registrations(:paid_one) # paid 2,000 of 10,000, so 8,000 still due
    assert paid.balance_due_paise > 0

    again = Registration.new(valid_attributes.merge(receipt: "PFD-AGAIN", phone: paid.phone, name: "Someone Else"))
    assert again.valid?

    other_batch = Registration.new(valid_attributes.merge(receipt: "PFD-AGAIN2", phone: paid.phone, batch: batches(:archived)))
    assert other_batch.valid?
  end

  test "a fully paid phone can also register again for the same batch" do
    paid = registrations(:paid_one)
    paid.update!(amount_paise: paid.batch.fees_paise)

    assert Registration.new(valid_attributes.merge(receipt: "PFD-AGAIN3", phone: paid.phone)).valid?
  end

  test "defaults to pending status" do
    assert Registration.new(valid_attributes).pending?
  end

  test "balance_due_paise is fees minus amount paid" do
    reg = registrations(:paid_one)
    assert_equal reg.batch.fees_paise - reg.amount_paise, reg.balance_due_paise
  end

  test "mark_paid! transitions to paid and stamps paid_at once" do
    reg = registrations(:pending_one)
    assert_nil reg.paid_at

    reg.mark_paid!("pay_abc123")
    reg.reload

    assert reg.paid?
    assert_equal "pay_abc123", reg.razorpay_payment_id
    assert_not_nil reg.paid_at
  end

  test "mark_paid! is idempotent — a second call does not re-fire side effects or move paid_at" do
    reg = registrations(:pending_one)
    reg.mark_paid!("pay_first")
    reg.reload
    first_paid_at = reg.paid_at

    assert_no_enqueued_jobs do
      reg.mark_paid!("pay_second")
    end
    reg.reload

    assert_equal "pay_first", reg.razorpay_payment_id, "should not overwrite the original payment id"
    assert_equal first_paid_at, reg.paid_at
  end

  test "mark_paid! enqueues the Pratibha notification job" do
    reg = registrations(:pending_one)
    assert_enqueued_with(job: NotifyPratibhaJob, args: [ reg.id ]) do
      reg.mark_paid!("pay_xyz")
    end
  end

  test "mark_paid! enqueues the WhatsApp receipt job regardless of email" do
    reg = registrations(:pending_one)
    assert_enqueued_with(job: SendWhatsappReceiptJob, args: [ reg.id ]) do
      reg.mark_paid!("pay_xyz")
    end
  end

  test "mark_paid! does not enqueue a confirmation email when no email is on file" do
    reg = registrations(:pending_one)
    assert_nil reg.email
    assert_no_enqueued_emails do
      reg.mark_paid!("pay_xyz")
    end
  end

  test "mark_paid! enqueues a confirmation email when an email is on file" do
    reg = registrations(:pending_one)
    reg.update!(email: "student@example.com")
    assert_enqueued_emails 1 do
      reg.mark_paid!("pay_xyz")
    end
  end

  test "paying ₹10 twice on one number leaves fee - 20, not fee - 10, on both rows" do
    batch = batches(:november)
    a = Registration.create!(batch: batch, name: "Akhil Yadav", phone: "9806370384", amount_paise: 1000, receipt: "PFD-T1", status: "paid")
    b = Registration.create!(batch: batch, name: "Akhil Yadav", phone: "9806370384", amount_paise: 1000, receipt: "PFD-T2", status: "paid")

    assert_equal 998_000, a.balance_due_paise
    assert_equal 998_000, b.balance_due_paise
  end

  test "different phone numbers are different students, each with their own balance" do
    batch = batches(:november)
    a = Registration.create!(batch: batch, name: "Akhil Yadav", phone: "9806370384", amount_paise: 1000, receipt: "PFD-T3", status: "paid")
    b = Registration.create!(batch: batch, name: "Akhil Yadav", phone: "9806370398", amount_paise: 1000, receipt: "PFD-T4", status: "paid")

    assert_equal 999_000, a.balance_due_paise
    assert_equal 999_000, b.balance_due_paise
    assert_equal 1_998_000, Registration.total_balance_due_paise([ a, b ])
  end

  test "balances are per batch - paying one batch doesn't reduce another's" do
    a = Registration.create!(batch: batches(:november), name: "Same Person", phone: "9555555555", amount_paise: 200_000, receipt: "PFD-T5", status: "paid")
    b = Registration.create!(batch: batches(:archived), name: "Same Person", phone: "9555555555", amount_paise: 100_000, receipt: "PFD-T6", status: "paid")

    assert_equal 800_000, a.balance_due_paise # 10,000 - 2,000
    assert_equal 400_000, b.balance_due_paise # 5,000 - 1,000
  end
end
