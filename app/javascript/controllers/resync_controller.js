import { Controller } from "@hotwired/stimulus"

// Updates broadcast while the connection was down are lost, so re-render the page when it comes back.
// The same goes for a page that loaded during a reply (stale): it missed what came before it connected.
export default class extends Controller {
  static values = { stale: Boolean }

  connect() {
    this.dropped = this.staleValue
    this.observer = new MutationObserver(() => this.connectionChanged())
    this.observer.observe(this.element, { attributes: true, attributeFilter: ["connected"] })
    if (this.element.hasAttribute("connected")) this.connectionChanged()
  }

  disconnect() {
    this.observer.disconnect()
  }

  connectionChanged() {
    if (!this.element.hasAttribute("connected")) {
      this.dropped = true
    } else if (this.dropped) {
      this.dropped = false
      this.refresh()
    }
  }

  // The composer keeps its draft through the morph (composer#keepDraft).
  refresh() {
    Turbo.renderStreamMessage('<turbo-stream action="refresh" method="morph" scroll="preserve"></turbo-stream>')
  }
}
