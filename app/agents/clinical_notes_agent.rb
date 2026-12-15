# An example agent built for one model: MedGemma, Google's open medical model, running on Ollama
# on this machine (ollama pull medgemma2:e4b). It turns a clinical note into structured data for
# a clinician to review:
#
#   ClinicalNotesAgent.new.ask(note).parsed
#   # => { "summary" => "...", "diagnoses" => [{ "name" => "Type 2 diabetes", "status" => "active" }],
#   #      "medications" => [...], "allergies" => ["penicillin"], "follow_ups" => [...] }
#
# Unlike ActionItemsAgent, it names its model and its server:
# - model:   medgemma2:e4b, registered from Ollama as an OpenAI-compatible model (provider :openai)
# - context: the "ollama" endpoint (LlmEndpoint, OLLAMA_API_BASE), so it needs no API key
# It has no tools: with a JSON schema, Ollama constrains the reply to the schema, so a local model
# can't call one anyway.
#
# Its output is extraction, not medical advice: show it to a clinician, and keep patient data on
# servers you're allowed to send it to. To run it elsewhere, pass both model: and context:.
class ClinicalNotesAgent < ApplicationAgent
  model "medgemma2:e4b", provider: :openai
  context -> { RubyLLM.context { |config| LlmEndpoint.find("ollama").configure(config) } }
  schema ClinicalNoteSchema
end
