# Razorpay backend — Pratibha Fashion Designing

Two endpoints, one webhook. The browser can only open the modal; the server
decides whether a seat is booked.

---

## 1. Setup

```ruby
# Gemfile
gem "razorpay"
```

```bash
bin/rails credentials:edit
```

```yaml
razorpay:
  key_id: rzp_live_xxxxxxxxxxxx
  key_secret: xxxxxxxxxxxxxxxxxxxxxxxx
  webhook_secret: pick-a-long-random-string
```

```ruby
# config/initializers/razorpay.rb
Razorpay.setup(
  Rails.application.credentials.dig(:razorpay, :key_id),
  Rails.application.credentials.dig(:razorpay, :key_secret)
)
```

**Dashboard → Account & Settings → Payment Capture: turn on auto-capture.**
An authorised-but-uncaptured payment is not in her account and Razorpay
refunds it automatically when the window expires.

---

## 2. Migration

```ruby
create_table :registrations do |t|
  t.string  :name,    null: false
  t.string  :phone,   null: false
  t.string  :city
  t.string  :level
  t.string  :slot
  t.integer :amount_paise, null: false
  t.string  :status, null: false, default: "pending"  # pending / paid / failed
  t.string  :razorpay_order_id
  t.string  :razorpay_payment_id
  t.string  :receipt, null: false
  t.timestamps
end
add_index :registrations, :razorpay_order_id, unique: true
add_index :registrations, :receipt, unique: true
```

---

## 3. Routes

```ruby
namespace :api do
  resources :registrations, only: [:create] do
    post :verify, on: :member
  end
end
post "/webhooks/razorpay", to: "webhooks#razorpay"
```

---

## 4. Controller

```ruby
module Api
  class RegistrationsController < ApplicationController
    skip_forgery_protection            # JSON endpoint; rate-limit instead
    BOOKING_PAISE = 200_000            # ₹2,000 — never taken from the client

    def create
      return render json: { error: "batch full" }, status: :gone if seats_left <= 0

      reg = Registration.new(
        name:  params.require(:name),
        phone: params.require(:phone).gsub(/\D/, ""),
        city:  params[:city],
        level: params[:level],
        slot:  params[:slot],
        amount_paise: BOOKING_PAISE,
        receipt: "PFD-#{SecureRandom.hex(4).upcase}"
      )
      return render json: { error: reg.errors.full_messages }, status: :unprocessable_entity unless reg.valid?

      order = Razorpay::Order.create(
        amount:   reg.amount_paise,
        currency: "INR",
        receipt:  reg.receipt,
        notes:    { name: reg.name, phone: reg.phone, slot: reg.slot }
      )
      reg.update!(razorpay_order_id: order.id)

      render json: {
        id:       reg.id,
        order_id: order.id,
        amount:   reg.amount_paise,
        key_id:   Rails.application.credentials.dig(:razorpay, :key_id)
      }
    end

    def verify
      reg = Registration.find(params[:id])

      # Use the order_id from OUR database, not the one the browser sent back.
      ok = Razorpay::Utility.verify_payment_signature(
        razorpay_order_id:   reg.razorpay_order_id,
        razorpay_payment_id: params.require(:razorpay_payment_id),
        razorpay_signature:  params.require(:razorpay_signature)
      )

      unless ok
        reg.update!(status: "failed")
        return render json: { error: "signature mismatch" }, status: :bad_request
      end

      # Belt and braces: ask Razorpay what it thinks the payment is.
      payment = Razorpay::Payment.fetch(params[:razorpay_payment_id])
      unless payment.status == "captured" && payment.amount == reg.amount_paise
        return render json: { error: "payment not captured" }, status: :bad_request
      end

      reg.update!(status: "paid", razorpay_payment_id: payment.id)
      RegistrationMailer.confirmation(reg).deliver_later
      notify_pratibha(reg)

      render json: { receipt: reg.receipt }
    rescue Razorpay::Error
      render json: { error: "verification failed" }, status: :bad_gateway
    end

    private

    def seats_left
      50 - Registration.where(status: "paid").count
    end

    def notify_pratibha(reg)
      # WhatsApp / SMS to 8839164902 so she sees it the moment it happens
    end
  end
end
```

A failed signature check means tampering. Reject it — don't retry, don't
treat it as a genuine payment.

---

## 5. Webhook (the safety net)

The browser can close, the phone can lose signal, the `verify` call can never
arrive. The webhook still fires, so the seat is never silently lost.

Dashboard → Settings → Webhooks. Subscribe to `payment.captured` and
`order.paid`, pointing at `https://yourdomain.com/webhooks/razorpay`.

```ruby
class WebhooksController < ApplicationController
  skip_forgery_protection

  def razorpay
    body   = request.body.read
    secret = Rails.application.credentials.dig(:razorpay, :webhook_secret)

    unless Razorpay::Utility.verify_webhook_signature(
             body, request.headers["X-Razorpay-Signature"], secret)
      return head :bad_request
    end

    event = JSON.parse(body)
    if event["event"] == "payment.captured"
      p   = event.dig("payload", "payment", "entity")
      reg = Registration.find_by(razorpay_order_id: p["order_id"])
      reg&.update!(status: "paid", razorpay_payment_id: p["id"])
    end

    head :ok    # always 200, or Razorpay keeps retrying
  end
end
```

Webhooks are delivered more than once. Keep the update idempotent — setting
`status` to `"paid"` twice is harmless, sending two WhatsApp messages is not.

---

## 6. Test before going live

Use `rzp_test_` keys first. Test UPI success id: `success@razorpay`.
Then check Dashboard → Transactions → Payments shows status **Captured**,
not Authorized. If it says Authorized, auto-capture is still off.

---

## Two things to decide with Pratibha

**Refunds.** If someone pays ₹2,000 and then drops out before the batch
starts, what happens? Put the answer on the page before launch — it prevents
almost every payment dispute.

**Seat counting.** `seats_left` above counts paid registrations only. If she
also fills seats by phone, those need to go into the same table or the site
will happily oversell the batch.
