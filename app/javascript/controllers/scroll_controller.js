import { Controller } from "@hotwired/stimulus"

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
