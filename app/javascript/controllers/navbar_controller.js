import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "menu", "toggle" ]

  connect() {

    console.log("Navbar controller connected")
  }

  toggleMenu() {
    this.menuTarget.classList.toggle("is-active")

    this.toggleTarget.classList.toggle("open")

    if (this.menuTarget.classList.contains("is-active")) {
      document.body.style.overflow = "hidden"
    } else {
      document.body.style.overflow = "auto"
    }
  }

  close() {
    this.menuTarget.classList.remove("is-active")
    this.toggleTarget.classList.remove("open")
    document.body.style.overflow = "auto"
  }
}
