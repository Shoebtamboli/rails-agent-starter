import { Controller } from "@hotwired/stimulus"

// Enter blurs, which fires change, so the form submits once.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }

  commit(event) {
    event.preventDefault()
    event.target.blur()
  }
}
