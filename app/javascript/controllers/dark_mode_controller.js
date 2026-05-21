import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "forecaster:theme"
const DARK_CLASS = "dark"

export default class extends Controller {
  connect() {
    const stored = localStorage.getItem(STORAGE_KEY)
    const prefersDark = window.matchMedia("(prefers-color-scheme: dark)").matches
    const useDark = stored ? stored === "dark" : prefersDark
    this._apply(useDark)
  }

  toggle() {
    const isDark = document.documentElement.classList.contains(DARK_CLASS)
    this._apply(!isDark)
    localStorage.setItem(STORAGE_KEY, isDark ? "light" : "dark")
  }

  _apply(useDark) {
    document.documentElement.classList.toggle(DARK_CLASS, useDark)
  }
}
