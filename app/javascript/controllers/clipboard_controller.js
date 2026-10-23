import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { text: String }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
    } catch {
      // The Clipboard API needs a secure page (HTTPS or localhost) and
      // permission, e.g. not when the app is opened over plain http on a LAN.
      if (!this.copyWithSelection()) return this.flash("Couldn't copy")
    }
    this.flash("Copied", true)
  }

  copyWithSelection() {
    const area = Object.assign(document.createElement("textarea"), { value: this.textValue })
    area.style.cssText = "position: fixed; opacity: 0"
    document.body.append(area)
    area.select()
    const copied = document.execCommand("copy")
    area.remove()
    return copied
  }

  flash(label, copied = false) {
    this.element.setAttribute("aria-label", label)
    this.element.title = label
    if (copied) this.element.dataset.copied = ""

    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      this.element.setAttribute("aria-label", "Copy reply")
      this.element.title = "Copy"
      delete this.element.dataset.copied
    }, 1500)
  }
}
