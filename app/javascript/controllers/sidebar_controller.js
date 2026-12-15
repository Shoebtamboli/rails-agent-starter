import { Controller } from "@hotwired/stimulus"

// Collapses the sidebar to a rail. The choice is kept in localStorage; the layout's head applies it before
// the page paints, so it doesn't flash open.
export default class extends Controller {
  static targets = ["toggle"]

  connect() {
    this.update()
  }

  toggle() {
    const collapsed = !this.collapsed
    if (collapsed) {
      document.documentElement.dataset.sidebar = "collapsed"
    } else {
      delete document.documentElement.dataset.sidebar
    }
    localStorage.setItem("sidebar", collapsed ? "collapsed" : "expanded")
    this.update()
  }

  update() {
    const label = this.collapsed ? "Expand sidebar" : "Collapse sidebar"
    this.toggleTarget.setAttribute("aria-expanded", String(!this.collapsed))
    this.toggleTarget.setAttribute("aria-label", label)
    this.toggleTarget.title = label
  }

  get collapsed() {
    return document.documentElement.dataset.sidebar === "collapsed"
  }
}
