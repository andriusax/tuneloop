import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  update({ target }) {
    const display = this.element.querySelector(`[data-display="${target.dataset.slider}"]`)
    if (!display) return

    switch (target.dataset.format) {
      case "percent":
        display.textContent = Math.round(target.value * 100) + "%"
        break
      case "db":
        display.textContent = parseFloat(target.value).toFixed(1) + " dB"
        break
      default:
        display.textContent = target.value
    }
  }
}
