import { Controller } from "@hotwired/stimulus"

// Saves the whole workout form in the background after any field changes, so leaving the page loses nothing.
export default class extends Controller {
  save() {
    const data = new FormData(this.element)
    data.set("autosave", "1")
    fetch(this.element.action, { method: "POST", body: data, headers: { Accept: "text/plain" }, credentials: "same-origin" })
  }
}
