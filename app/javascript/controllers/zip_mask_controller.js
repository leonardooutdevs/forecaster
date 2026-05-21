import { Controller } from "@hotwired/stimulus"

const MAX_DIGITS = 8
const BR_HYPHEN_AFTER = 5

export default class extends Controller {
  static targets = ["input"]
  static values = {
    addressPlaceholder: String,
    zipPlaceholder: String,
  }

  connect() {
    this._boundHandler = (event) => this._handle(event)
    this._listener = (event) => this._onInput(event)
    window.addEventListener("segmented-control:changed", this._boundHandler)
    if (this.element.dataset.segmentedControlActiveModeValue === "zip") this._enableZipMode()
  }

  disconnect() {
    window.removeEventListener("segmented-control:changed", this._boundHandler)
    if (this.hasInputTarget) this.inputTarget.removeEventListener("input", this._listener)
  }

  _handle(event) {
    if (event.detail.mode === "zip") return this._enableZipMode()
    this._enableAddressMode()
  }

  _enableZipMode() {
    if (!this.hasInputTarget) return
    this.inputTarget.setAttribute("inputmode", "numeric")
    this.inputTarget.setAttribute("placeholder", this.zipPlaceholderValue)
    this.inputTarget.addEventListener("input", this._listener)
  }

  _enableAddressMode() {
    if (!this.hasInputTarget) return
    this.inputTarget.setAttribute("inputmode", "text")
    this.inputTarget.setAttribute("placeholder", this.addressPlaceholderValue)
    this.inputTarget.removeEventListener("input", this._listener)
  }

  _onInput() {
    const digits = this.inputTarget.value.replace(/\D/g, "").slice(0, MAX_DIGITS)
    this.inputTarget.value = digits.length > BR_HYPHEN_AFTER
      ? `${digits.slice(0, BR_HYPHEN_AFTER)}-${digits.slice(BR_HYPHEN_AFTER)}`
      : digits
  }
}
