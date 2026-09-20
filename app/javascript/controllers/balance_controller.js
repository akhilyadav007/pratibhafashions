import { Controller } from "@hotwired/stimulus"

// Pay what's still owed after the registration amount: look up by phone,
// pick full or half, pay through a Razorpay Payment Link. As with
// registration, the amount is decided by the server, and the signature
// is verified there.
export default class extends Controller {
  static targets = [
    "lookupStep", "resultsStep", "doneStep",
    "phoneField", "lookupErr", "lookupButton", "results", "payErr",
    "doneMessage", "regid", "receiptLink"
  ]

  connect() {
    this.phone = ""
    this.handleRedirectReturn()
  }

  /* A completed payment comes back as a fresh page load with a query
     param, not a JS callback - see PaymentCallbacksController. */
  handleRedirectReturn() {
    const params = new URLSearchParams(window.location.search)
    const receipt = params.get("paid_receipt")
    const failed = params.get("payment_failed")
    if (!receipt && !failed) return

    if (receipt) {
      this.doneMessageTarget.textContent = "Payment mil gaya. Neeche se receipt download kar lijiye — updated balance ke saath."
      this.regidTarget.textContent = receipt
      this.receiptLinkTarget.href = `/receipts/${encodeURIComponent(receipt)}`
      this.show(this.doneStepTarget)
    } else {
      this.showLookupError("Payment poora nahi hua. Apna number dobara daal kar dekhiye ya 88391 64902 par call kijiye.")
      this.show(this.lookupStepTarget)
    }

    window.history.replaceState({}, "", window.location.pathname + window.location.hash)
  }

  lookup(event) {
    event.preventDefault()
    const phone = this.phoneFieldTarget.value.replace(/\D/g, "")
    this.lookupErrTarget.classList.remove("show")

    if (phone.length !== 10) {
      return this.showLookupError("10 digit ka mobile number likhiye.")
    }

    this.lookupButtonTarget.disabled = true
    fetch("/api/balance_payments/lookup", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ phone: phone })
    })
      .then((r) => (r.ok ? r.json() : Promise.reject()))
      .then((out) => {
        this.lookupButtonTarget.disabled = false
        if (out.registrations.length === 0) {
          return this.showLookupError("Is number par koi balance baaki nahi hai. Sawaal ho toh 88391 64902 par call kijiye.")
        }
        this.phone = phone
        this.renderResults(out.registrations)
        this.show(this.resultsStepTarget)
      })
      .catch(() => {
        this.lookupButtonTarget.disabled = false
        this.showLookupError("Kuch gadbad ho gayi. Dobara koshish kijiye ya 88391 64902 par call kijiye.")
      })
  }

  renderResults(registrations) {
    this.resultsTarget.replaceChildren(...registrations.map((r) => this.card(r)))
  }

  card(r) {
    const el = document.createElement("div")
    el.className = "summary"

    const title = document.createElement("p")
    title.className = "pay-now"
    const label = document.createElement("span")
    label.textContent = `${r.name} · ${r.batch}`
    const due = document.createElement("span")
    due.textContent = `₹${r.balance_due_rupees.toLocaleString("en-IN")} baaki`
    title.append(label, due)
    el.append(title)

    el.append(this.payButton(`Pay full ₹${r.balance_due_rupees.toLocaleString("en-IN")}`, r.id, "full", "btn submit"))
    if (r.installment_rupees) {
      el.append(this.payButton(`Ya abhi ₹${r.installment_rupees.toLocaleString("en-IN")}, baaki baad me`, r.id, "installment", "btn submit btn-alt"))
    }
    return el
  }

  payButton(text, registrationId, option, classes) {
    const btn = document.createElement("button")
    btn.type = "button"
    btn.className = classes
    btn.textContent = text
    btn.addEventListener("click", () => this.pay(btn, registrationId, option))
    return btn
  }

  createPaymentLink(registrationId, option) {
    return fetch("/api/balance_payments", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ registration_id: registrationId, phone: this.phone, option: option })
    }).then((r) => (r.ok ? r.json() : Promise.reject()))
  }

  pay(btn, registrationId, option) {
    this.payErrTarget.classList.remove("show")
    const original = btn.textContent
    btn.disabled = true
    btn.textContent = "Opening secure checkout…"

    this.createPaymentLink(registrationId, option)
      .then((link) => {
        // A plain top-level redirect, not a popup or iframe - nothing
        // here for a WebView or a browser's activation rules to block.
        window.location.href = link.short_url
      })
      .catch(() => {
        btn.disabled = false
        btn.textContent = original
        this.payErrTarget.classList.add("show")
      })
  }

  back(event) {
    event.preventDefault()
    this.show(this.lookupStepTarget)
  }

  show(step) {
    ;[this.lookupStepTarget, this.resultsStepTarget, this.doneStepTarget].forEach((el) => {
      el.hidden = el !== step
    })
  }

  showLookupError(message) {
    this.lookupErrTarget.textContent = message
    this.lookupErrTarget.classList.add("show")
  }
}
