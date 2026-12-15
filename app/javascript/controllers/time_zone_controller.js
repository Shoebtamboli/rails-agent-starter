import { Controller } from "@hotwired/stimulus"

// Picks the browser's time zone in a <select>; the server can't know it.
export default class extends Controller {
  connect() {
    const zone = Intl.DateTimeFormat().resolvedOptions().timeZone
    if ([ ...this.element.options ].some((option) => option.value === zone)) this.element.value = zone
  }
}
