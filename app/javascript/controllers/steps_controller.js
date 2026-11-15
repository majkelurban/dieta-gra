import { Controller } from "@hotwired/stimulus"

// Recipe steps as tiles: add, remove, move; numbers follow the order.
export default class extends Controller {
  static targets = ["list", "template"]

  connect() { this.renumber() }

  add() {
    this.listTarget.insertAdjacentHTML("beforeend", this.templateTarget.innerHTML)
    this.renumber()
    this.listTarget.lastElementChild.querySelector("textarea").focus()
  }

  remove(e) { e.currentTarget.closest("[data-step]").remove(); this.renumber() }

  up(e) {
    const tile = e.currentTarget.closest("[data-step]")
    if (tile.previousElementSibling) tile.previousElementSibling.before(tile)
    this.renumber()
  }

  down(e) {
    const tile = e.currentTarget.closest("[data-step]")
    if (tile.nextElementSibling) tile.nextElementSibling.after(tile)
    this.renumber()
  }

  renumber() {
    this.listTarget.querySelectorAll("[data-step]").forEach((el, i) => { el.querySelector("[data-num]").textContent = i + 1 })
  }
}
