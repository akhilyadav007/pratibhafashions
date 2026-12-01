import { Controller } from "@hotwired/stimulus"

// Tilts an element in 3D toward the pointer, with a soft light glare.
// Children marked data-depth float at different depths (CSS translateZ).
// Mouse/pen only; does nothing on touch or with reduced motion.
export default class extends Controller {
  static values = { max: { type: Number, default: 7 } }

  connect() {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return
    if (!window.matchMedia("(hover: hover)").matches) return
    this.move = this.move.bind(this)
    this.leave = this.leave.bind(this)
    this.element.addEventListener("pointermove", this.move)
    this.element.addEventListener("pointerleave", this.leave)
    this.element.classList.add("is-tiltable")
  }

  disconnect() {
    this.element.removeEventListener("pointermove", this.move)
    this.element.removeEventListener("pointerleave", this.leave)
  }

  move(e) {
    const r = this.element.getBoundingClientRect()
    const x = (e.clientX - r.left) / r.width
    const y = (e.clientY - r.top) / r.height
    const m = this.maxValue
    this.element.style.transition = "transform .18s ease-out"
    this.element.style.transform = `perspective(1000px) rotateX(${((0.5 - y) * m).toFixed(2)}deg) rotateY(${((x - 0.5) * m * 1.3).toFixed(2)}deg)`
    this.element.style.setProperty("--gx", `${(x * 100).toFixed(1)}%`)
    this.element.style.setProperty("--gy", `${(y * 100).toFixed(1)}%`)
    this.element.style.setProperty("--glare", "1")
  }

  leave() {
    this.element.style.transition = "transform .6s cubic-bezier(.2,.8,.2,1)"
    this.element.style.transform = ""
    this.element.style.setProperty("--glare", "0")
  }
}
