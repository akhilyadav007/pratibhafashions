import { Controller } from "@hotwired/stimulus"

// The home-page "film": a short opening title sequence, then pinned
// full-screen scenes that play as the visitor scrolls.
//
// Each scene is tall; its stage sticks to the screen while the visitor
// scrolls through it. This controller turns scroll position into a
// progress value --p (0 → 1) on each scene, plus data-step for scenes
// whose captions change in steps. All the motion itself is CSS.
//
// With reduced motion (or no JavaScript) the scenes are simply shown as
// still, full-screen panels one after another.
export default class extends Controller {
  static targets = ["scene", "intro", "track"]

  connect() {
    this.reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (this.reduced) {
      this.element.classList.add("film--still")
      this.introTarget?.remove()
      return
    }
    this.element.classList.add("film--playing")
    this.update = this.update.bind(this)
    this.onScroll = () => {
      if (this.ticking) return
      this.ticking = true
      requestAnimationFrame(() => { this.ticking = false; this.update() })
    }
    this.onResize = () => { this.measure(); this.update() }
    window.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("resize", this.onResize)
    this.measure()
    this.update()
    this.playIntro()
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onResize)
    clearTimeout(this.introTimer)
    this.removeSkip?.()
  }

  // How far the tracking-shot strip has to travel sideways.
  measure() {
    this.trackTargets.forEach((track) => {
      const travel = Math.max(track.scrollWidth - window.innerWidth, 0)
      track.closest("[data-cinema-target=scene]").style.setProperty("--travel", `${travel}px`)
    })
  }

  update() {
    const vh = window.innerHeight
    this.sceneTargets.forEach((scene) => {
      const r = scene.getBoundingClientRect()
      if (r.bottom < -vh || r.top > vh * 2) return
      const span = Math.max(r.height - vh, 1)
      const p = Math.min(Math.max(-r.top / span, 0), 1)
      scene.style.setProperty("--p", p.toFixed(4))
      const steps = Number(scene.dataset.steps || 0)
      if (steps) scene.dataset.step = Math.min(steps - 1, Math.floor(p * steps))
    })
  }

  // "Pratibha Fashions presents…": once per visit, and any input skips it.
  playIntro() {
    const intro = this.hasIntroTarget ? this.introTarget : null
    if (!intro) return
    let seen = false
    try { seen = sessionStorage.getItem("pf-film-intro") === "1" } catch {}
    if (seen || window.scrollY > 10) { intro.remove(); return }
    try { sessionStorage.setItem("pf-film-intro", "1") } catch {}

    const finish = () => {
      if (!intro.isConnected) return
      intro.classList.add("is-done")
      this.removeSkip?.()
      setTimeout(() => intro.remove(), 900)
    }
    intro.classList.add("is-playing")
    this.introTimer = setTimeout(finish, 2900)
    const skip = () => { clearTimeout(this.introTimer); finish() }
    const events = ["wheel", "touchstart", "keydown", "pointerdown"]
    events.forEach((e) => window.addEventListener(e, skip, { passive: true, once: true }))
    this.removeSkip = () => events.forEach((e) => window.removeEventListener(e, skip))
  }
}
