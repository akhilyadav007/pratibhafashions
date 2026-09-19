import { Controller } from "@hotwired/stimulus"

// Enter a phone number, get a download link for each paid receipt (and one
// combined PDF when there's more than one). Only paid payments are listed.
export default class extends Controller {
  static targets = ["phoneField", "err", "button", "results"]

  lookup(event) {
    event.preventDefault()
    this.errTarget.classList.remove("show")
    this.resultsTarget.replaceChildren()

    const phone = this.phoneFieldTarget.value.replace(/\D/g, "")
    if (phone.length !== 10) {
      return this.showError("10 digit ka mobile number likhiye.")
    }

    this.buttonTarget.disabled = true
    fetch("/api/receipts/lookup", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ phone: phone })
    })
      .then((r) => (r.ok ? r.json() : Promise.reject()))
      .then((out) => {
        this.buttonTarget.disabled = false
        if (out.receipts.length === 0) {
          return this.showError("Is number par koi paid payment nahi mila. Sawaal ho toh 88391 64902 par call kijiye.")
        }
        this.render(out)
      })
      .catch(() => {
        this.buttonTarget.disabled = false
        this.showError("Kuch gadbad ho gayi. Dobara koshish kijiye ya 88391 64902 par call kijiye.")
      })
  }

  render(out) {
    const box = document.createElement("div")
    box.className = "summary"

    out.receipts.forEach((r) => {
      const row = document.createElement("p")
      const label = document.createElement("span")
      label.textContent = `${r.batch} · ${r.paid_on || ""} · ₹${r.paid_rupees.toLocaleString("en-IN")} · ${r.receipt}`
      const link = document.createElement("a")
      link.href = `/receipts/${encodeURIComponent(r.receipt)}`
      link.setAttribute("download", "")
      link.textContent = "Download"
      row.append(label, link)
      box.append(row)
    })
    this.resultsTarget.append(box)

    if (out.all_url) {
      const all = document.createElement("a")
      all.className = "btn submit"
      all.href = out.all_url
      all.setAttribute("download", "")
      all.textContent = "Download all receipts (one PDF)"
      this.resultsTarget.append(all)
    }
  }

  showError(message) {
    this.errTarget.textContent = message
    this.errTarget.classList.add("show")
  }
}
