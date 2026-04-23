import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["body", "info", "prev", "next"]
  static values  = { page: { type: Number, default: 1 }, perPage: { type: Number, default: 50 } }

  connect() { this.apply() }

  next()  { if (this.pageValue < this.totalPages) { this.pageValue++; this.apply(); this.scrollToTop() } }
  prev()  { if (this.pageValue > 1)               { this.pageValue--; this.apply(); this.scrollToTop() } }
  reset() { this.pageValue = 1; this.apply() }

  scrollToTop() {
    const top = this.element.getBoundingClientRect().top + window.scrollY - 80
    window.scrollTo({ top, behavior: "smooth" })
  }

  apply() {
    const rows  = Array.from(this.bodyTarget.rows)
    const total = rows.length
    const start = (this.pageValue - 1) * this.perPageValue
    const end   = start + this.perPageValue

    rows.forEach((row, i) => { row.hidden = i < start || i >= end })

    const from = Math.min(start + 1, total)
    const to   = Math.min(end, total)
    if (this.hasInfoTarget) this.infoTarget.textContent = `${from}–${to} of ${total}`

    if (this.hasPrevTarget) this.prevTarget.disabled = this.pageValue <= 1
    if (this.hasNextTarget) this.nextTarget.disabled = this.pageValue >= this.totalPages
  }

  get totalPages() {
    return Math.ceil(this.bodyTarget.rows.length / this.perPageValue)
  }
}
