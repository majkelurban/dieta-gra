import { Controller } from "@hotwired/stimulus"

// Tag chips with suggestions (a datalist of tags that already exist). Enter or comma adds, x removes.
export default class extends Controller {
  static targets = ["input", "chips", "field"]

  connect() { this.tags = this.fieldTarget.value.split(",").map(t => t.trim().toLowerCase()).filter(Boolean); this.render() }

  keydown(e) {
    if (e.key === "Enter" || e.key === ",") { e.preventDefault(); this.commit() }
    else if (e.key === "Backspace" && this.inputTarget.value === "" && this.tags.length) { this.tags.pop(); this.render() }
  }

  commit() {
    const v = this.inputTarget.value.replace(/,/g, "").trim().toLowerCase()
    if (v && !this.tags.includes(v)) this.tags.push(v)
    this.inputTarget.value = ""
    this.render()
  }

  pick() { if (this.tagsList().includes(this.inputTarget.value.trim().toLowerCase())) this.commit() }

  tagsList() { return Array.from(this.element.querySelectorAll("datalist option")).map(o => o.value.toLowerCase()) }

  remove(e) { this.tags = this.tags.filter(t => t !== e.currentTarget.dataset.tag); this.render() }

  render() {
    this.fieldTarget.value = this.tags.join(", ")
    this.chipsTarget.innerHTML = ""
    this.tags.forEach(t => {
      const b = document.createElement("button")
      b.type = "button"; b.dataset.tag = t; b.dataset.action = "tags#remove"
      b.className = "rounded-full bg-surface-2 px-3 py-1 text-sm"
      b.textContent = `${t} ✕`
      this.chipsTarget.appendChild(b)
    })
  }
}
