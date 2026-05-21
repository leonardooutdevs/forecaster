import { Controller } from "@hotwired/stimulus"

const DOCK_CLASS = "is-docked"

export default class extends Controller {
  connect() {
    if (this.element.dataset.searching === "true") {
      requestAnimationFrame(() => this.element.classList.add(DOCK_CLASS))
    }
  }
}
