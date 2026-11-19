import { Controller } from "@hotwired/stimulus"

// Updates broadcast while the connection was down are lost, so re-render the page when it comes back.
export default class extends Controller {
  connect() {
    this.observer = new MutationObserver(() => this.connectionChanged())
    this.observer.observe(this.element, { attributes: true, attributeFilter: ["connected"] })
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
