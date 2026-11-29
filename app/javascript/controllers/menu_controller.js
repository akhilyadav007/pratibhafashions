import { Controller } from "@hotwired/stimulus"

// The phone menu: the three-line button in the nav opens every nav link in
// a panel. Closes on a link tap, Escape, a tap outside, or leaving the page.
export default class extends Controller {
  static targets = ["button"]

  connect() {
    this.close = this.close.bind(this)
    this.onKey = (e) => { if (e.key === "Escape") this.close() }
    this.onOutside = (e) => { if (!this.element.contains(e.target)) this.close() }
    document.addEventListener("keydown", this.onKey)
    document.addEventListener("click", this.onOutside)
    // so Turbo never restores a page with the menu still open
    document.addEventListener("turbo:before-cache", this.close)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKey)
    document.removeEventListener("click", this.onOutside)
    document.removeEventListener("turbo:before-cache", this.close)
  }

  toggle() {
    this.set(!this.element.classList.contains("is-open"))
  }

  close() {
    this.set(false)
  }

  set(open) {
    this.element.classList.toggle("is-open", open)
    this.buttonTarget.setAttribute("aria-expanded", open)
    this.buttonTarget.setAttribute("aria-label", open ? "Close menu" : "Open menu")
  }
}
