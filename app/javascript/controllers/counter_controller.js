import { Controller } from "@hotwired/stimulus"

// Counts numbers up from zero the first time they scroll into view.
// The real number is already in the HTML, so search engines and
// visitors without JavaScript (or with reduced motion) see it as is.
export default class extends Controller {
  connect() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return
    if (!("IntersectionObserver" in window)) return
    this.items = [...this.element.querySelectorAll("[data-count]")]
    this.io = new IntersectionObserver((entries) => {
      if (!entries.some((e) => e.isIntersecting)) return
      this.io.disconnect()
      this.items.forEach((el) => this.run(el))
    }, { threshold: 0.4 })
    this.io.observe(this.element)
  }

  disconnect() {
    this.io?.disconnect()
  }

  run(el) {
    const to = Number(el.dataset.count)
    const suffix = el.dataset.suffix || ""
    const start = performance.now()
    const dur = 1400
    const tick = (now) => {
      const p = Math.min((now - start) / dur, 1)
      const eased = 1 - Math.pow(1 - p, 4)
      el.textContent = `${Math.round(to * eased)}${suffix}`
      if (p < 1) requestAnimationFrame(tick)
    }
    requestAnimationFrame(tick)
  }
}
