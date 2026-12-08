import { Controller } from "@hotwired/stimulus"

// The 3-step registration card: details -> payment -> confirmed.
// The payment link is created server-side with the amount decided by
// the server, and the signature is verified server-side using our own
// payment_link_id — nothing here can be trusted to actually book a
// seat on its own.
export default class extends Controller {
  static targets = [
    "step1", "step2", "step3",
    "stepIndicator1", "stepIndicator2", "stepIndicator3",
    "nameField", "phoneField", "cityField", "emailField", "levelField", "slotField", "batchField",
    "err1", "err2",
    "payfor", "payButton", "regid", "receiptLink"
  ]

  static values = { bookingRupees: Number }

  connect() {
    this.booking = {}
    this.chooseBatch()
    this.handleRedirectReturn()
  }

  /* Several batches can be open, each with its own fees. Picking one
     updates every amount on the form (the [data-batch-text] spans). The
     server still decides what is charged, from the batch id. */
  chooseBatch() {
    if (!this.hasBatchFieldTarget || this.batchFieldTarget.tagName !== "SELECT") return
    const option = this.batchFieldTarget.selectedOptions[0]
    if (!option) return
    const values = { name: option.dataset.name, booking: option.dataset.booking, fees: option.dataset.fees,
                     balance: option.dataset.balance, seats: option.dataset.seats }
    this.element.querySelectorAll("[data-batch-text]").forEach((el) => {
      const v = values[el.dataset.batchText]
      if (v !== undefined) el.textContent = v
    })
    this.bookingRupeesValue = Number(option.dataset.bookingRaw)
    if (this.hasPayButtonTarget && !this.payButtonTarget.disabled) this.payButtonTarget.textContent = this.payButtonLabel()
  }

  selectedBatchName() {
    if (!this.hasBatchFieldTarget || this.batchFieldTarget.tagName !== "SELECT") return ""
    return this.batchFieldTarget.selectedOptions[0]?.dataset.name || ""
  }

  /* A completed payment comes back as a fresh page load with a query
     param, not a JS callback - see PaymentCallbacksController. */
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
      preferred_slot: this.slotFieldTarget.value,
      batch_id: this.hasBatchFieldTarget ? this.batchFieldTarget.value : undefined
    }
    const batchName = this.selectedBatchName()
    this.payforTarget.textContent = [this.booking.name, batchName, this.booking.preferred_slot].filter(Boolean).join(" · ")
    this.showStep(2)
  }

  pay(event) {
    event.preventDefault()

    const btn = this.payButtonTarget
    this.err2Target.classList.remove("show")
    btn.disabled = true
    btn.textContent = "Opening secure checkout…"

    this.createPaymentLink(this.booking)
      .then((link) => {
        // A plain top-level redirect, not a popup or iframe - nothing
        // here for a WebView or a browser's activation rules to block.
        window.location.href = link.short_url
      })
      .catch(() => {
        btn.disabled = false
        btn.textContent = this.payButtonLabel()
        this.err2Target.classList.add("show")
      })
  }

  /* POST the student's details, get back { id, short_url }. The server
     decides the amount and creates the Razorpay Payment Link - nothing
     here can set what gets charged. */
  createPaymentLink(data) {
    return fetch("/api/registrations", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data)
    }).then((r) => {
      if (!r.ok) throw new Error("payment link failed")
      return r.json()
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
