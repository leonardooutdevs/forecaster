import { Controller } from "@hotwired/stimulus"

const CONDITION_CLASS_PREFIX = "bg-condition-"
const CONDITIONS = ["clear", "cloudy", "rain", "snow", "storm", "fog", "unknown"]

const PARTICLE_SPECS = {
  clear:   { kind: "twinkle",   count: 30, glyph: "✦", durationMin: 2,   durationMax: 5 },
  cloudy:  { kind: "drift",     count: 18, glyph: "—", durationMin: 8,   durationMax: 14 },
  rain:    { kind: "raindrop",  count: 40, glyph: ",", durationMin: 1.5, durationMax: 3 },
  snow:    { kind: "snowflake", count: 30, glyph: "*", durationMin: 4,   durationMax: 8 },
  storm:   { kind: "lightning", count: 6,  glyph: "~", durationMin: 6,   durationMax: 10 },
  fog:     { kind: "mist",      count: 22, glyph: ".", durationMin: 5,   durationMax: 9 },
  unknown: { kind: "twinkle",   count: 14, glyph: "✦", durationMin: 4,   durationMax: 8 },
}

export default class extends Controller {
  connect() {
    this._sync = this._sync.bind(this)
    this._observer = new MutationObserver(this._sync)
    this._observeResultArea()
    document.addEventListener("turbo:load", this._sync)
    this._sync()
  }

  _observeResultArea() {
    const target = document.getElementById("forecast_result") || document.querySelector("main") || document.body
    this._observer.observe(target, { childList: true, subtree: true })
  }

  disconnect() {
    this._observer?.disconnect()
    document.removeEventListener("turbo:load", this._sync)
  }

  _sync() {
    const node = document.querySelector("main [data-condition]")
    this._apply(node?.dataset?.condition || "clear")
  }

  _apply(condition) {
    if (!CONDITIONS.includes(condition)) return
    if (document.body.dataset.appliedCondition === condition) return
    document.body.dataset.appliedCondition = condition
    CONDITIONS.forEach((c) => document.body.classList.remove(`${CONDITION_CLASS_PREFIX}${c}`))
    document.body.classList.add(`${CONDITION_CLASS_PREFIX}${condition}`)
    this._renderParticles(condition)
  }

  _renderParticles(condition) {
    const layer = document.getElementById("particles-layer")
    if (!layer) return
    layer.innerHTML = ""
    const spec = PARTICLE_SPECS[condition]
    if (!spec) return

    for (let i = 0; i < spec.count; i++) {
      const span = document.createElement("span")
      span.className = `particle particle--${spec.kind}`
      span.textContent = spec.glyph
      span.style.left = `${Math.random() * 100}%`
      span.style.top = `${Math.random() * 100}%`
      span.style.animationDuration = `${spec.durationMin + Math.random() * (spec.durationMax - spec.durationMin)}s`
      span.style.animationDelay = `${Math.random() * spec.durationMax}s`
      layer.appendChild(span)
    }
  }
}
