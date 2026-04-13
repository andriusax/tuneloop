import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["header", "body"]

  connect() {
    this.currentKey = null
    this.currentDir = null
  }

  sort(event) {
    const th = event.currentTarget
    const key = th.dataset.sortKey
    const type = th.dataset.sortType || "string"

    if (this.currentKey === key) {
      this.currentDir = this.currentDir === "asc" ? "desc" : "asc"
    } else {
      this.currentDir = (type === "date") ? "desc" : "asc"
      this.currentKey = key
    }

    const rows = Array.from(this.bodyTarget.querySelectorAll("tr"))
    rows.sort((a, b) => {
      const aVal = a.dataset[key] || ""
      const bVal = b.dataset[key] || ""
      let cmp
      if (type === "date") {
        cmp = new Date(aVal) - new Date(bVal)
      } else if (type === "number") {
        cmp = Number(aVal) - Number(bVal)
      } else {
        cmp = aVal.localeCompare(bVal, undefined, { sensitivity: "base" })
      }
      return this.currentDir === "asc" ? cmp : -cmp
    })

    rows.forEach(row => this.bodyTarget.appendChild(row))

    this.headerTargets.forEach(h => {
      h.classList.remove("sorted-asc", "sorted-desc")
    })
    th.classList.add(this.currentDir === "asc" ? "sorted-asc" : "sorted-desc")

    this.dispatch("sorted")
  }
}
