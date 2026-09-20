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
    "payfor", "payButton", "regid", "receiptLink"
  ]

  static values = { bookingRupees: Number }

  connect() {
    this.booking = {}
    this.handleRedirectReturn()
  }

  /* Checkout now always runs in Razorpay's redirect mode (see
     openCheckout below) rather than the in-page popup, so a completed
     payment comes back as a fresh page load with a query param instead
     of a JS callback. This picks that up on load. */
  handleRedirectReturn() {
    const params = new URLSearchParams(window.location.search)
    const receipt = params.get("paid_receipt")
    const failed = params.get("payment_failed")
    if (!receipt && !failed) return

    if (receipt) {
      this.regidTarget.textContent = receipt
      this.receiptLinkTarget.href = `/receipts/${encodeURIComponent(receipt)}`
      this.receiptLinkTarget.hidden = false
      this.showStep(3)
    } else {
      this.err1Target.textContent = "Payment poora nahi hua. Apni details dobara bhariye ya 88391 64902 par call kijiye."
      this.err1Target.classList.add("show")
    }

    // Drop the query param so refreshing the page doesn't replay this.
    window.history.replaceState({}, "", window.location.pathname + window.location.hash)
  }

  payButtonLabel() {
    return `Pay ₹${this.bookingRupeesValue.toLocaleString("en-IN")} securely`
  }

  /* Validates locally (free) before moving to payment. A number can
     register or pay more than once - what's owed is tracked per
     registration in the admin panel, not enforced here. */
  toPay(event) {
    event.preventDefault()

    const name = this.nameFieldTarget.value.trim()
    const phone = this.phoneFieldTarget.value.replace(/\D/g, "")

    if (name.length < 3 || phone.length !== 10) {
      this.err1Target.classList.add("show")
      return
    }
    this.err1Target.classList.remove("show")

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

    /* Kick off order creation now, while the user is still reading the
       payment screen, rather than waiting for the pay click. Razorpay's
       own checkout code checks navigator.userActivation - Safari expires
       that far more aggressively than Chrome does across a real network
       round trip, which is what was causing "This browser is not
       supported" for some users on iOS Safari even after switching to
       redirect mode. Pre-fetching means pay() below usually resolves this
       promise instantly (already-settled), so rzp.open() runs effectively
       synchronously with the tap instead of after a fetch. */
    this.orderPromise = this.createOrder(this.booking)
  }

  pay(event) {
    event.preventDefault()

    const btn = this.payButtonTarget
    this.err2Target.classList.remove("show")
    btn.disabled = true
    btn.textContent = "Opening secure checkout…"

    const orderPromise = this.orderPromise || this.createOrder(this.booking)
    orderPromise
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

  /* redirect: true + callback_url send the whole checkout (not just
     the result) through a full page trip to Razorpay's own site and
     back to PaymentCallbacksController, instead of an iframe/popup on
     this page. That in-page iframe is what "This browser is not
     supported" turned out to mean - Razorpay's own script creates it
     and shows that alert if it never gets a working window, which
     happens behind some ad-blockers, content filters, and inside
     in-app browsers (Razorpay's own docs name Instagram, Facebook
     Messenger, Opera and UC browser as iframe-unsupported and recommend
     exactly this callback_url flow for them). Nothing here can be
     trusted anyway - PaymentCallbacksController redoes the signature
     check server-side before marking anything paid. */
  openCheckout(order) {
    const rzp = new Razorpay({
      key: order.key_id, // key_id only, never the secret
      order_id: order.order_id, // ties payment to the order
      amount: order.amount, // paise, from the server
      currency: "INR",
      name: "Pratibha Fashions",
      description: "Course registration amount",
      prefill: {
        name: this.booking.name,
        contact: "+91" + this.booking.phone, // country code cuts OTP drop-off
        email: this.booking.email || undefined
      },
      notes: { city: this.booking.city, batch: this.booking.preferred_slot },
      theme: { color: "#4B0F1F" },
      callback_url: order.callback_url,
      redirect: true,
      modal: {
        ondismiss: () => this.err2Target.classList.add("show")
      }
    })
    rzp.open()
  }

  back(event) {
    event.preventDefault()
    this.orderPromise = null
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
