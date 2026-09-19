import { Controller } from "@hotwired/stimulus"

// The 3-step registration card: details -> payment -> confirmed.
// The order is created server-side, the amount comes from the server,
// and the signature is verified server-side using our own order_id —
// nothing here can be trusted to actually book a seat on its own.
export default class extends Controller {
  static targets = [
    "step1", "step2", "step3",
    "stepIndicator1", "stepIndicator2", "stepIndicator3",
    "nameField", "phoneField", "cityField", "emailField", "levelField", "slotField",
    "err1", "err2",
    "toPayButton", "payfor", "payButton", "regid", "receiptLink"
  ]

  static values = { bookingRupees: Number }

  connect() {
    this.booking = {}
  }

  payButtonLabel() {
    return `Pay ₹${this.bookingRupeesValue.toLocaleString("en-IN")} securely`
  }

  /* Validates locally first (free), then asks the server whether this
     phone already has a paid seat for the batch — a cheap early warning.
     The real enforcement is Registration's own create-time validation;
     this just puts the message somewhere sane instead of after Pay. */
  toPay(event) {
    event.preventDefault()

    const name = this.nameFieldTarget.value.trim()
    const phone = this.phoneFieldTarget.value.replace(/\D/g, "")

    if (name.length < 3 || phone.length !== 10) {
      this.showError1("Naam aur 10 digit ka mobile number likhiye.")
      return
    }
    this.err1Target.classList.remove("show")

    const btn = this.toPayButtonTarget
    btn.disabled = true
    btn.textContent = "Checking…"

    const proceed = () => {
      this.booking = {
        name: name,
        phone: phone,
        city: this.cityFieldTarget.value.trim(),
        email: this.emailFieldTarget.value.trim(),
        experience_level: this.levelFieldTarget.value,
        preferred_slot: this.slotFieldTarget.value
      }
      this.payforTarget.textContent = `${this.booking.name} · ${this.booking.preferred_slot} batch`
      this.showStep(2)
    }

    this.checkPhone(phone)
      .then(({ already, dueRupees }) => {
        btn.disabled = false
        btn.textContent = "Continue to payment"

        if (dueRupees > 0) {
          this.showError1(`Is mobile number par ₹${dueRupees.toLocaleString("en-IN")} ka balance baaki hai. Balance bharne ke liye "Pay balance" page par jaaiye — clear hone ke baad hi naya registration ho payega.`, "/pay-balance")
        } else if (already) {
          this.showError1("Yeh mobile number is batch ke liye already registered hai. Sawaal ho toh 88391 64902 par call kijiye.")
        } else {
          proceed()
        }
      })
      .catch(() => {
        // Can't confirm either way — let them continue rather than block
        // a legitimate registration on our own network hiccup. The
        // create-time validation still backstops a genuine duplicate.
        btn.disabled = false
        btn.textContent = "Continue to payment"
        proceed()
      })
  }

  checkPhone(phone) {
    return fetch("/api/registrations/check_phone", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ phone: phone })
    })
      .then((r) => (r.ok ? r.json() : Promise.reject()))
      .then((out) => ({ already: !!out.already_registered, dueRupees: out.balance_due_rupees || 0 }))
  }

  showError1(message, linkHref) {
    this.err1Target.textContent = message
    if (linkHref) {
      const link = document.createElement("a")
      link.href = linkHref
      link.textContent = " Balance yahan bhariye →"
      this.err1Target.append(link)
    }
    this.err1Target.classList.add("show")
  }

  /* rzp.open() must run inside the click handler — browsers block popups
     opened from an async callback. So we create the order first, then open. */
  pay(event) {
    event.preventDefault()

    const btn = this.payButtonTarget
    this.err2Target.classList.remove("show")
    btn.disabled = true
    btn.textContent = "Opening secure checkout…"

    this.createOrder(this.booking)
      .then((order) => {
        btn.disabled = false
        btn.textContent = this.payButtonLabel()
        this.openCheckout(order)
      })
      .catch(() => {
        btn.disabled = false
        btn.textContent = this.payButtonLabel()
        this.err2Target.classList.add("show")
      })
  }

  /* POST the student's details, get back { id, order_id, key_id, amount }.
     The server calls the Razorpay Orders API with amount in paise —
     the amount here is an echo of what the server decided, not a value
     the browser can set. */
  createOrder(data) {
    return fetch("/api/registrations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data)
    }).then((r) => {
      if (!r.ok) throw new Error("order failed")
      return r.json()
    })
  }

  openCheckout(order) {
    const rzp = new Razorpay({
      key: order.key_id, // key_id only, never the secret
      order_id: order.order_id, // ties payment to the order
      amount: order.amount, // paise, from the server
      currency: "INR",
      name: "Pratibha Fashions",
      description: "3 month course — registration amount",
      prefill: {
        name: this.booking.name,
        contact: "+91" + this.booking.phone, // country code cuts OTP drop-off
        email: this.booking.email || undefined
      },
      notes: { city: this.booking.city, batch: this.booking.preferred_slot },
      theme: { color: "#4B0F1F" },
      handler: (res) => this.verify(order.id, res),
      modal: {
        ondismiss: () => this.err2Target.classList.add("show")
      }
    })
    rzp.on("payment.failed", () => this.err2Target.classList.add("show"))
    rzp.open()
  }

  /* The server recomputes the HMAC and only then marks the seat booked.
     A successful modal means nothing until this call comes back ok. */
  verify(registrationId, res) {
    fetch(`/api/registrations/${registrationId}/verify`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        razorpay_order_id: res.razorpay_order_id,
        razorpay_payment_id: res.razorpay_payment_id,
        razorpay_signature: res.razorpay_signature
      })
    })
      .then((r) => (r.ok ? r.json() : Promise.reject()))
      .then((out) => {
        this.regidTarget.textContent = out.receipt || res.razorpay_payment_id
        if (out.receipt) {
          this.receiptLinkTarget.href = `/receipts/${encodeURIComponent(out.receipt)}`
          this.receiptLinkTarget.hidden = false
        }
        this.showStep(3)
      })
      .catch(() => {
        this.err2Target.classList.add("show")
      })
  }

  back(event) {
    event.preventDefault()
    this.showStep(1)
  }

  showStep(n) {
    [this.step1Target, this.step2Target, this.step3Target].forEach((el, i) => {
      el.classList.toggle("show", i === n - 1)
    })
    ;[this.stepIndicator1Target, this.stepIndicator2Target, this.stepIndicator3Target].forEach((el, i) => {
      const step = i + 1
      el.className = step === n ? "on" : (step < n ? "done" : "")
    })
    this.element.scrollIntoView({ behavior: "smooth", block: "start" })
  }
}
