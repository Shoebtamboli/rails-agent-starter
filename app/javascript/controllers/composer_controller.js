import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "files", "chips", "chip", "model", "webSearch", "thinking", "menu", "badge", "option", "mode", "send"]

  connect() {
    this.restoreDraft()
    this.resize()
    this.updateToggles()
  }

  // What a visitor typed before signing in (auth-modal controller).
  restoreDraft() {
    const draft = sessionStorage.getItem("draft")
    if (!draft || this.inputTarget.value) return
    this.inputTarget.value = draft
    sessionStorage.removeItem("draft")
  }

  // Search and Think show only for models that support them (data-web-search / data-thinking on each option).
  updateToggles() {
    if (!this.hasModelTarget) return
    const model = this.modelTarget.selectedOptions[0]?.dataset ?? {}
    if (this.hasWebSearchTarget) this.webSearchTarget.hidden = model.webSearch !== "true"
    if (this.hasThinkingTarget) this.thinkingTarget.hidden = model.thinking !== "true"
  }

  // Shift+Enter adds a line; Enter during IME composition picks a candidate.
  submitOnEnter(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing) return
    event.preventDefault()
    if (this.inputTarget.value.trim() && !this.responding) this.element.requestSubmit()
  }

  resize() {
    this.inputTarget.style.height = "auto"
    this.inputTarget.style.height = `${this.inputTarget.scrollHeight}px`
  }

  showFiles() {
    this.chipsTarget.replaceChildren(...[...this.filesTarget.files].map((file, index) => {
      const chip = this.chipTarget.content.firstElementChild.cloneNode(true)
      chip.querySelector("span").textContent = file.name

      const remove = chip.querySelector("button")
      remove.setAttribute("aria-label", `Remove ${file.name}`)
      remove.addEventListener("click", () => this.removeFile(index))
      return chip
    }))
  }

  removeFile(index) {
    const kept = new DataTransfer()
    ;[...this.filesTarget.files].forEach((file, i) => { if (i !== index) kept.items.add(file) })
    this.filesTarget.files = kept.files
    this.showFiles()
  }

  count(event) {
    this.updateCount(event.currentTarget)
  }

  updateCount(menu) {
    const badge = this.badgeTargets.find((badge) => badge.dataset.countFor === menu.id)
    const checked = this.optionTargets.filter((box) => box.checked && menu.contains(box)).length
    badge.textContent = checked
    badge.hidden = checked === 0
  }

  suggest({ params: { prompt, skills = [], connectors = [], mode = "auto", attach = false } }) {
    this.inputTarget.value = prompt
    this.check("skill_names[]", skills)
    this.check("connector_ids[]", connectors)
    this.modeTargets.forEach((radio) => { radio.checked = radio.value === mode })

    this.menuTargets.forEach((menu) => this.updateCount(menu))
    this.resize()
    this.inputTarget.focus()
    if (attach) this.filesTarget.click()
  }

  check(name, values) {
    this.optionTargets.filter((box) => box.name === name).forEach((box) => {
      box.checked = values.map(String).includes(box.value)
    })
  }

  // Send is hidden while a reply is being written (application.css), and Enter does what Send does.
  get responding() {
    return !this.sendTarget.checkVisibility()
  }

  // The page re-renders after a dropped connection (resync controller): keep what the user is typing.
  keepDraft(event) {
    if (this.inputTarget.value) event.preventDefault()
  }

  // Stop submits this form too, and must keep what the user is typing.
  reset(event) {
    if (!event.detail.success || event.detail.formSubmission?.submitter?.hasAttribute("data-stop")) return
    this.inputTarget.value = ""
    this.filesTarget.value = ""
    this.showFiles()
    this.resize()
  }
}
