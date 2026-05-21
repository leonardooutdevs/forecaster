import { Controller } from "@hotwired/stimulus"

const SWITCH_DELAY_MS = 180

export default class extends Controller {
  static targets = ["segment", "input", "indicator"]
  static values = { activeMode: { type: String, default: "address" } }

  connect() {
    this._positionIndicator()
  }

  switch(event) {
    const mode = event.params.mode
    if (mode === this.activeModeValue) return

    this.activeModeValue = mode
    this._positionIndicator()
    setTimeout(() => {
      if (this.hasInputTarget) {
        this.inputTarget.value = ""
        this.inputTarget.name = mode === "zip" ? "zip" : "address"
      }
      this._dispatchChanged(mode)
    }, SWITCH_DELAY_MS)
  }

  activeModeValueChanged() {
    this.segmentTargets.forEach((segment) => {
      segment.classList.toggle("is-active", segment.dataset.segmentedControlModeParam === this.activeModeValue)
    })
  }

  _positionIndicator() {
    if (!this.hasIndicatorTarget) return
    const active = this.segmentTargets.find((s) => s.dataset.segmentedControlModeParam === this.activeModeValue)
    if (!active) return
    this.indicatorTarget.style.transform = `translateX(${active.offsetLeft}px)`
    this.indicatorTarget.style.width = `${active.offsetWidth}px`
  }

  _dispatchChanged(mode) {
    window.dispatchEvent(new CustomEvent("segmented-control:changed", { detail: { mode } }))
  }
}
