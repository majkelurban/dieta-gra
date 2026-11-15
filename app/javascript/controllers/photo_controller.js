import { Controller } from "@hotwired/stimulus"

// Shows a preview of the chosen photo before saving.
export default class extends Controller {
  static targets = ["input", "preview", "empty"]

  choose() {
    const file = this.inputTarget.files[0]
    if (!file) return
    this.previewTarget.src = URL.createObjectURL(file)
    this.previewTarget.classList.remove("hidden")
    if (this.hasEmptyTarget) this.emptyTarget.classList.add("hidden")
  }
}
