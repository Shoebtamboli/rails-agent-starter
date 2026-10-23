import { Controller } from "@hotwired/stimulus"

// Saves a single-field form when the field changes. Enter commits by blurring,
// which fires the change event, so it submits once.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  commit(event) {
    event.preventDefault()
    event.target.blur()
  }
}
