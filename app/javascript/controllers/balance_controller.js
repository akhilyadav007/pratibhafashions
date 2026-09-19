import { Controller } from "@hotwired/stimulus"

// Pay what's still owed after the registration amount: look up by phone,
// pick full or half, pay through Razorpay. As with registration, the
// amount is decided by the server, and the signature is verified there.
export default class extends Controller {
  static targets = [
    "lookupStep", "resultsStep", "doneStep",
    "phoneField", "lookupErr", "lookupButton", "results", "payErr",
    "doneMessage", "regid", "receiptLink"
  ]

  connect() {
    this.phone = ""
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

  /* rzp.open() must run inside the click handler, so the order is created
     first (async) and then checkout opens, same as the registration flow. */
  pay(btn, registrationId, option) {
    this.payErrTarget.classList.remove("show")
    const original = btn.textContent
    btn.disabled = true
    btn.textContent = "Opening secure checkout…"

    fetch("/api/balance_payments", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ registration_id: registrationId, phone: this.phone, option: option })
    })
      .then((r) => (r.ok ? r.json() : Promise.reject()))
      .then((order) => {
        btn.disabled = false
        btn.textContent = original
        this.openCheckout(order)
      })
      .catch(() => {
        btn.disabled = false
        btn.textContent = original
        this.payErrTarget.classList.add("show")
      })
  }

  openCheckout(order) {
    const rzp = new Razorpay({
      key: order.key_id,
      order_id: order.order_id,
      amount: order.amount,
      currency: "INR",
      name: "Pratibha Fashions",
      description: "Course fee — balance payment",
      prefill: { contact: "+91" + this.phone },
      theme: { color: "#4B0F1F" },
      handler: (res) => this.verify(order.id, res),
      modal: { ondismiss: () => this.payErrTarget.classList.add("show") }
    })
    rzp.on("payment.failed", () => this.payErrTarget.classList.add("show"))
    rzp.open()
  }

  verify(paymentId, res) {
    fetch(`/api/balance_payments/${paymentId}/verify`, {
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
        const left = out.balance_due_rupees
        this.doneMessageTarget.textContent = left > 0
          ? `₹${out.paid_rupees.toLocaleString("en-IN")} mil gaya. Baaki ₹${left.toLocaleString("en-IN")} — aap yahin se ya pehli class par de sakte hain.`
          : `₹${out.paid_rupees.toLocaleString("en-IN")} mil gaya. Aapka poora payment ho gaya — koi balance baaki nahi.`
        this.regidTarget.textContent = out.receipt
        this.receiptLinkTarget.href = `/receipts/${encodeURIComponent(out.receipt)}`
        this.show(this.doneStepTarget)
      })
      .catch(() => this.payErrTarget.classList.add("show"))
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
