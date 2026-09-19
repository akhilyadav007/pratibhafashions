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

  test "razorpay_order_id allows multiple nils but not duplicates" do
    assert Registration.new(valid_attributes.merge(receipt: "PFD-A", razorpay_order_id: nil)).valid?
    assert Registration.new(valid_attributes.merge(receipt: "PFD-B", razorpay_order_id: nil)).valid?

    dup = Registration.new(valid_attributes.merge(
      receipt: "PFD-C", razorpay_order_id: registrations(:paid_one).razorpay_order_id
    ))
    assert_not dup.valid?
  end

  test "email is optional but validated when present" do
    assert Registration.new(valid_attributes.merge(email: "")).valid?
    assert Registration.new(valid_attributes.merge(email: "student@example.com")).valid?
    assert_not Registration.new(valid_attributes.merge(email: "not-an-email")).valid?
  end

  test "a phone with a paid registration but balance still due is told the amount owed" do
    paid = registrations(:paid_one) # paid 2,000 of 10,000
    again = Registration.new(valid_attributes.merge(receipt: "PFD-DUE", phone: paid.phone, name: "Someone Else"))

    assert_not again.valid?
    assert_includes again.errors[:phone], "has ₹8,000 balance due from an earlier registration"
  end

  test "a phone that owes a balance is blocked from other batches too" do
    paid = registrations(:paid_one)
    other = Registration.new(valid_attributes.merge(receipt: "PFD-DUE2", phone: paid.phone, batch: batches(:archived)))

    assert_not other.valid?
  end

  test "a fully paid phone cannot register again for the same batch" do
    paid = registrations(:paid_one)
    paid.update!(amount_paise: paid.batch.fees_paise)
    dup = Registration.new(valid_attributes.merge(receipt: "PFD-DUP", phone: paid.phone))

    assert_not dup.valid?
    assert_includes dup.errors[:phone], "is already registered and paid for this batch"
  end

  test "once the balance is cleared the same phone can join a new batch" do
    paid = registrations(:paid_one)
    paid.update!(amount_paise: paid.batch.fees_paise)
    other_batch = Registration.new(valid_attributes.merge(
      receipt: "PFD-OTHERBATCH", phone: paid.phone, batch: batches(:archived)
    ))
    assert other_batch.valid?
  end

  test "a phone with only a failed or pending attempt can still register" do
    pending = registrations(:pending_one)
    assert_not pending.paid?

    retry_attempt = Registration.new(valid_attributes.merge(receipt: "PFD-RETRY", phone: pending.phone))
    assert retry_attempt.valid?
  end

  test "the duplicate-phone check only applies on create, not when editing an existing paid row" do
    paid = registrations(:paid_one)
    other_paid = Registration.create!(valid_attributes.merge(
      receipt: "PFD-OTHERPAID", phone: "9199990000", status: "paid"
    ))

    # Editing an unrelated field on an existing row must not re-trigger the
    # create-time check against itself or against paid_one's phone.
    other_paid.notes = "just a note"
    assert other_paid.valid?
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
end
