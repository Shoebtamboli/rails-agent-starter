import { Controller } from "@hotwired/stimulus"

// Keeps the conversation pinned to the newest message, including while
// assistant chunks stream in over Turbo.
export default class extends Controller {
  connect() {
    this.toBottom()
    this.observer = new MutationObserver(() => this.toBottom())
    this.observer.observe(this.element, { childList: true, subtree: true, characterData: true })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  toBottom() {
    this.element.scrollTop = this.element.scrollHeight
  }
}
