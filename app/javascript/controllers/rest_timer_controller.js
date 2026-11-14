import { Controller } from "@hotwired/stimulus"

// Rest timer. Ticking a set stores the end time in sessionStorage, because the page reloads on every submit.
export default class extends Controller {
  static targets = ["label", "bar"]
  static values = { seconds: { type: Number, default: 90 } }

  connect() { this.render(); this.timer = setInterval(() => this.render(), 500) }
  disconnect() { clearInterval(this.timer) }

  start() { sessionStorage.setItem("restUntil", String(Date.now() + this.secondsValue * 1000)) }
  add() { sessionStorage.setItem("restUntil", String(this.until() + 30000)); this.render() }
  skip() { sessionStorage.removeItem("restUntil"); this.render() }
  until() { return Number(sessionStorage.getItem("restUntil") || 0) }

  render() {
    const left = Math.ceil((this.until() - Date.now()) / 1000)
    if (left > 0) {
      this.barTarget.hidden = false
      this.labelTarget.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, "0")}`
    } else if (this.until() > 0) {
      sessionStorage.removeItem("restUntil")
      this.barTarget.hidden = true
      if (navigator.vibrate) navigator.vibrate([200, 100, 200])
    } else {
      this.barTarget.hidden = true
    }
  }
}
