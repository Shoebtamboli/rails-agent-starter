import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "files", "chips", "model", "webSearch"]

  connect() {
    this.resize()
    this.updateWebSearch()
  }

  // The Search toggle only appears for models whose provider offers web search.
  updateWebSearch() {
    if (!this.hasModelTarget || !this.hasWebSearchTarget) return
    this.webSearchTarget.hidden = this.modelTarget.selectedOptions[0]?.dataset.webSearch !== "true"
  }

  // Enter sends, Shift+Enter adds a line. Ignored while an IME is composing.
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
      const chip = document.createElement("li")
      chip.className = "flex items-center gap-1 rounded-lg border border-neutral-200 py-0.5 pr-1 pl-2 text-xs dark:border-neutral-600"
      chip.textContent = file.name

      const remove = document.createElement("button")
      remove.type = "button"
      remove.textContent = "×"
      remove.setAttribute("aria-label", `Remove ${file.name}`)
      remove.className = "rounded px-1 text-neutral-500 hover:bg-neutral-100 dark:hover:bg-neutral-800"
      remove.addEventListener("click", () => this.removeFile(index))

      chip.append(remove)
      return chip
    }))
  }

  removeFile(index) {
    const kept = new DataTransfer()
    ;[...this.filesTarget.files].forEach((file, i) => { if (i !== index) kept.items.add(file) })
    this.filesTarget.files = kept.files
    this.showFiles()
  }

  // Updates the count badge on a Skills/Connectors button.
  count(event) {
    this.updateCount(event.currentTarget)
  }

  updateCount(menu) {
    const badge = this.element.querySelector(`[data-count-for="${menu.id}"]`)
    const checked = menu.querySelectorAll("input[type=checkbox]:checked").length
    badge.textContent = checked
    badge.hidden = checked === 0
  }

  // A starter prompt: fills in the message and its settings, but doesn't send.
  suggest({ params: { prompt, skills = [], connectors = [], mode = "auto", attach = false } }) {
    this.inputTarget.value = prompt
    this.check("skill_names[]", skills)
    this.check("connector_ids[]", connectors)

    const modeInput = this.element.querySelector(`input[name="mode"][value="${mode}"]`)
    if (modeInput) modeInput.checked = true

    this.element.querySelectorAll("[popover]").forEach((menu) => this.updateCount(menu))
    this.resize()
    this.inputTarget.focus()
    if (attach) this.filesTarget.click()
  }

  check(name, values) {
    this.element.querySelectorAll(`input[type=checkbox][name="${name}"]`).forEach((box) => {
      box.checked = values.map(String).includes(box.value)
    })
  }

  get responding() {
    return document.querySelector("#chat_status [data-responding]") !== null
  }

  // New-chat redirects away; in a conversation the server replaces the form.
  // Stop submits this form too, but must keep whatever the user is typing.
  reset(event) {
    if (!event.detail.success || event.detail.formSubmission?.submitter?.hasAttribute("data-stop")) return
    this.inputTarget.value = ""
    this.filesTarget.value = ""
    this.showFiles()
    this.resize()
  }
}
