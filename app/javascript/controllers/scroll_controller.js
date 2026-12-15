import { Controller } from "@hotwired/stimulus"

// Follows the newest message. A link to one message (search results) opens there instead.
export default class extends Controller {
  connect() {
    const linked = location.hash && document.getElementById(location.hash.slice(1))
    linked ? linked.scrollIntoView() : this.toBottom()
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
