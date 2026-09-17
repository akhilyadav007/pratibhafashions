import { Controller } from "@hotwired/stimulus"

// Fades/slides an element in the first time it scrolls into view.
// Pairs with the .reveal/.is-visible CSS in styles.css, which itself
// backs off entirely under prefers-reduced-motion.
export default class extends Controller {
  connect() {
    if (!("IntersectionObserver" in window)) {
      this.element.classList.add("is-visible")
      return
    }

    this.observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible")
            this.observer.unobserve(entry.target)
          }
        })
      },
      { threshold: 0.15 }
    )
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
  }
}
