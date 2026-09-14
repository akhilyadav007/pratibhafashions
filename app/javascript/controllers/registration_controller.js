import { Controller } from "@hotwired/stimulus"

// The 3-step registration card: details -> payment -> confirmed.
// Order creation and signature verification happen server-side (phase 3).
// This controller only drives the step UI and client-side validation —
// nothing here can be trusted to actually book a seat.
export default class extends Controller {
  static targets = [
    "step1", "step2", "step3",
    "stepIndicator1", "stepIndicator2", "stepIndicator3",
    "nameField", "phoneField", "cityField", "levelField", "slotField",
    "err1", "err2",
    "payfor", "payButton", "regid"
  ]

  static values = {
    courseFee: { type: Number, default: 10000 }, // rupees
    bookingPct: { type: Number, default: 0.20 }
  }

  connect() {
    this.booking = {}
  }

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
      level: this.levelFieldTarget.value,
      slot: this.slotFieldTarget.value,
      amount: Math.round(this.courseFeeValue * this.bookingPctValue)
    }
    this.payforTarget.textContent = `${this.booking.name} · ${this.booking.slot} batch`
    this.showStep(2)
  }

  // TODO(phase 3): replace this stub with the real order-create + Razorpay
  // Standard Checkout call from the static app.js reference implementation —
  // create the order server-side, open the modal, verify the signature
  // server-side using our own order_id before showing step 3.
  pay(event) {
    event.preventDefault()

    this.err2Target.classList.remove("show")
    this.payButtonTarget.disabled = true
    this.payButtonTarget.textContent = "Opening secure checkout…"

    setTimeout(() => {
      this.payButtonTarget.disabled = false
      this.payButtonTarget.textContent = "Pay ₹2,000 securely"
      this.regidTarget.textContent = "PFD-STUB0001"
      this.showStep(3)
    }, 400)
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
