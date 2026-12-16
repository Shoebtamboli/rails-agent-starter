import { Controller } from "@hotwired/stimulus"

// The sign-in modal on the new-chat page for visitors. Opened by its link, and by sending a message.
export default class extends Controller {
  static targets = ["dialog", "frame"]

  open() {
    const draft = this.element.querySelector("[name=content]")?.value.trim()
    if (draft) sessionStorage.setItem("draft", draft) // the composer restores it after sign-in
    this.frameTarget.src = this.element.querySelector("header a").href
    this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  // Signed in: the response is a page without the modal's frame, so leave for it. The cached
  // pages are a visitor's.
  finish(event) {
    event.preventDefault()
    this.close() // or Back would show it open
    Turbo.cache.clear()
    Turbo.visit(event.detail.response.url)
  }
}
