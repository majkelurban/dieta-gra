import { Controller } from "@hotwired/stimulus"

// Opens and closes a native <dialog>. Esc closes it natively; a click on the backdrop closes it too.
// An open dialog survives a Turbo morph (e.g. removing one overdue meal from the list), so the
// user can keep going through the list instead of being thrown out of the modal.
export default class extends Controller {
  static targets = [ "dialog" ]

  connect() {
    this.keepOpen = (event) => {
      const { target, detail } = event
      if (target === this.dialogTarget && detail.attributeName === "open" && target.open) event.preventDefault()
    }
    document.addEventListener("turbo:before-morph-attribute", this.keepOpen)
  }

  disconnect() {
    document.removeEventListener("turbo:before-morph-attribute", this.keepOpen)
  }

  open() { this.dialogTarget.showModal() }
  close() { this.dialogTarget.close() }

  backdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }
}
