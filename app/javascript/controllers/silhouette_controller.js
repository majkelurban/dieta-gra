import { Controller } from "@hotwired/stimulus"

// Highlights the measuring line of the focused field on the silhouette and shows its "how to measure" tip.
// Also copies a left value into the matching right field. Without JS the silhouette stays plain and the tips stay under the fields.
export default class extends Controller {
  static targets = ["line", "tip"]
  static values = { fallback: String }

  show({ params: { field, tip } }) {
    this.lineTargets.forEach((line) => { line.style.display = line.dataset.field === field ? "" : "none" })
    if (this.hasTipTarget) this.tipTarget.textContent = tip || this.fallbackValue
  }

  copy({ params: { from, to } }) {
    const source = this.element.querySelector(`#${from}`)
    const target = this.element.querySelector(`#${to}`)
    if (source && target && source.value !== "") target.value = source.value
  }
}
