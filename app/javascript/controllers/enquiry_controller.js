import { Controller } from "@hotwired/stimulus"

// Builds a WhatsApp message from an enquiry form and opens it.
// Nothing is posted to our server. Forms on different pages set their own
// opening line (intro) and label for the select (topic); quantity, date and
// contact fields are optional.
export default class extends Controller {
  static targets = ["name", "service", "qty", "date", "contact", "details"]
  static values = {
    intro: { type: String, default: "Namaste Pratibha Fashions, I have an enquiry." },
    topic: { type: String, default: "Requirement" }
  }

  send(e) {
    e.preventDefault()
    const val = (name) => (this[`has${name}Target`] ? this[`${name.toLowerCase()}Target`].value.trim() : "")
    const lines = [
      this.introValue,
      `Name / organisation: ${val("Name")}`,
      `${this.topicValue}: ${val("Service")}`
    ]
    if (val("Contact")) lines.push(`Contact: ${val("Contact")}`)
    if (val("Qty")) lines.push(`Quantity: ${val("Qty")}`)
    if (val("Date")) lines.push(`Needed by: ${val("Date")}`)
    if (val("Details")) lines.push(`Details: ${val("Details")}`)
    window.open(`https://wa.me/918839164902?text=${encodeURIComponent(lines.join("\n"))}`, "_blank", "noopener")
  }
}
