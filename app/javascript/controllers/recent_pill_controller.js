import { Controller } from "@hotwired/stimulus"

const ADDRESS_SEGMENT_PARAM = "address"

export default class extends Controller {
  fill(event) {
    const address = event.currentTarget.dataset.recentPillAddressValue
    const form = event.currentTarget.closest("form") || document.querySelector("form[data-controller~='segmented-control']")
    if (!form) return

    this._switchToAddressMode(form)
    const input = form.querySelector("[data-segmented-control-target='input']")
    if (input) {
      input.value = address
      input.name = ADDRESS_SEGMENT_PARAM
    }
    form.requestSubmit()
  }

  _switchToAddressMode(form) {
    const segment = form.querySelector(`[data-segmented-control-mode-param="${ADDRESS_SEGMENT_PARAM}"]`)
    if (segment) segment.click()
  }
}
