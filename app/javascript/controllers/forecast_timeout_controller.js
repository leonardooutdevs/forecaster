import { Controller } from "@hotwired/stimulus"

const TIMEOUT_MS = 30000

export default class extends Controller {
  static values = { weatherSlot: String, timeoutMessage: String }

  connect() {
    this._timer = setTimeout(() => this._render(), TIMEOUT_MS)
    this._cancel = () => this._clear()
    document.addEventListener("turbo:before-stream-render", this._cancel)
  }

  disconnect() {
    this._clear()
    document.removeEventListener("turbo:before-stream-render", this._cancel)
  }

  _clear() {
    if (this._timer) clearTimeout(this._timer)
    this._timer = null
  }

  _render() {
    const slot = document.getElementById(this.weatherSlotValue)
    if (slot) slot.innerHTML = `<div class="glass-error-rose rounded p-4">${this.timeoutMessageValue}</div>`
  }
}
