import { Controller } from "@hotwired/stimulus"

// Dictation through the browser's Web Speech API. The mic button stays hidden
// where the API is missing (e.g. Firefox).
export default class extends Controller {
  static targets = ["button", "input"]

  connect() {
    const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition
    if (!Recognition) return

    this.recognition = new Recognition()
    this.recognition.lang = navigator.language
    this.recognition.continuous = true
    this.recognition.interimResults = false
    this.recognition.onresult = (event) => this.append(event)
    this.recognition.onend = () => this.buttonTarget.setAttribute("aria-pressed", "false")
    this.buttonTarget.hidden = false
  }

  disconnect() {
    this.recognition?.abort()
  }

  toggle() {
    if (this.buttonTarget.getAttribute("aria-pressed") === "true") {
      this.recognition.stop()
    } else {
      this.recognition.start()
      this.buttonTarget.setAttribute("aria-pressed", "true")
    }
  }

  append(event) {
    const spoken = [...event.results].slice(event.resultIndex)
      .filter((result) => result.isFinal)
      .map((result) => result[0].transcript.trim())
      .join(" ")
    if (!spoken) return

    const current = this.inputTarget.value.trimEnd()
    this.inputTarget.value = current ? `${current} ${spoken}` : spoken
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
  }
}
