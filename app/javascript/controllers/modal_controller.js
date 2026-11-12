import { Controller } from "@hotwired/stimulus"

// Opens and closes a native <dialog>. Esc closes it natively; a click on the backdrop closes it too.
export default class extends Controller {
  static targets = ["dialog"]

  open() { this.dialogTarget.showModal() }
  close() { this.dialogTarget.close() }

  backdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }
}
