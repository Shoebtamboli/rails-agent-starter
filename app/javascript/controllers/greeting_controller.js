import { Controller } from "@hotwired/stimulus"

// Greets by the time of day where the user is; the server can't know their time zone.
export default class extends Controller {
  static values = { name: String }

  connect() {
    const hour = new Date().getHours()
    const part = hour < 5 ? "evening" : hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening"
    this.element.textContent = `Good ${part}${this.nameValue && `, ${this.nameValue}`}`
  }
}
