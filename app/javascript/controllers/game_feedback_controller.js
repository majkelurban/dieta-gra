import { Controller } from "@hotwired/stimulus"

// Short vibration and a soft two-note beep for the XP toast (a longer one on level-up). Both can be switched off on the game
// screen. Browsers may refuse sound before the first tap; that is silently ignored.
export default class extends Controller {
  static values = { sound: Boolean, vibration: Boolean, levelUp: Boolean }

  connect() {
    if (this.vibrationValue && navigator.vibrate) navigator.vibrate(this.levelUpValue ? [40, 60, 90] : 30)
    if (this.soundValue) this.beep()
    this.timer = setTimeout(() => this.element.remove(), this.levelUpValue ? 6000 : 3000)
  }

  disconnect() { clearTimeout(this.timer) }

  beep() {
    try {
      const ctx = new (window.AudioContext || window.webkitAudioContext)()
      const notes = this.levelUpValue ? [523, 659, 784] : [660, 880]
      notes.forEach((freq, i) => {
        const osc = ctx.createOscillator(), gain = ctx.createGain(), t = ctx.currentTime + i * 0.12
        osc.frequency.value = freq
        gain.gain.setValueAtTime(0.0001, t)
        gain.gain.exponentialRampToValueAtTime(0.12, t + 0.02)
        gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.18)
        osc.connect(gain).connect(ctx.destination)
        osc.start(t); osc.stop(t + 0.2)
      })
      setTimeout(() => ctx.close(), 800)
    } catch (_) {}
  }
}
