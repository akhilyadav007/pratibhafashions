import { Controller } from "@hotwired/stimulus"

// A soft light that follows the pointer across a dark section.
export default class extends Controller {
  connect() {
    if (!window.matchMedia("(hover: hover)").matches) return
    this.move = (e) => {
      const r = this.element.getBoundingClientRect()
      this.element.style.setProperty("--sx", `${e.clientX - r.left}px`)
      this.element.style.setProperty("--sy", `${e.clientY - r.top}px`)
    }
    this.element.addEventListener("pointermove", this.move)
  }

  disconnect() {
    if (this.move) this.element.removeEventListener("pointermove", this.move)
  }
}
