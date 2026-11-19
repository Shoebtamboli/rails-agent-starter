import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "files", "chips", "model", "webSearch", "menu", "badge", "option", "code", "mode", "send"]

  connect() {
    this.resize()
    this.updateWebSearch()
  }

  updateWebSearch() {
    if (!this.hasModelTarget || !this.hasWebSearchTarget) return
    this.webSearchTarget.hidden = this.modelTarget.selectedOptions[0]?.dataset.webSearch !== "true"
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

  count(event) {
    this.updateCount(event.currentTarget)
  }

  updateCount(menu) {
    const badge = this.badgeTargets.find((badge) => badge.dataset.countFor === menu.id)
    const checked = this.optionTargets.filter((box) => box.checked && menu.contains(box)).length
    badge.textContent = checked
    badge.hidden = checked === 0
  }

  suggest({ params: { prompt, skills = [], connectors = [], mode = "auto", attach = false, runCode = false } }) {
    this.inputTarget.value = prompt
    this.check("skill_names[]", skills)
    this.check("connector_ids[]", connectors)
    if (this.hasCodeTarget) this.codeTarget.checked = runCode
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
