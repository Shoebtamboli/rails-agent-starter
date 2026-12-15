# An example agent built for one model: MedGemma, Google's open medical model, running on Ollama
# on this machine (ollama pull medgemma2:e4b). It turns a clinical note into structured data for
# a clinician to review:
#
#   ClinicalNotesAgent.extract(note)
#   # => { "summary" => "...", "diagnoses" => [{ "name" => "Type 2 diabetes", "status" => "active" }],
#   #      "medications" => [...], "allergies" => ["penicillin"], "follow_ups" => [...] }
#
# It names its model and its server, so it runs with no setup:
# - model:   medgemma2:e4b, registered from Ollama as an OpenAI-compatible model (provider :openai)
# - context: the "ollama" endpoint (LlmEndpoint, OLLAMA_API_BASE), so it needs no API key
# It has no tools: with a JSON schema, Ollama constrains the reply to the schema, so a local model
# can't call one anyway.
#
# Its output is extraction, not medical advice: show it to a clinician, and keep patient data on
# servers you're allowed to send it to. To run it elsewhere, pass both model: and context: to new.
class ClinicalNotesAgent < ApplicationAgent
  model "medgemma2:e4b", provider: :openai
  context -> { RubyLLM.context { |config| LlmEndpoint.find("ollama").configure(config) } }
  schema ClinicalNoteSchema

  self.summary = "Turns a clinical note into structured data: diagnoses, medications, allergies and follow-ups, " \
                 "for a clinician to review. Runs on MedGemma on this machine."
  self.input_label = "Clinical note"
  self.setup_hint = "Run Ollama and pull the model: ollama pull medgemma2:e4b. Then click Check servers in Settings → Models."
  self.example_input = <<~NOTE
    58-year-old man seen for diabetes review. Known type 2 diabetes and hypertension.
    HbA1c 8.4%, up from 7.6%. Complains of tingling in both feet; query peripheral neuropathy.
    Plan: increase metformin from 500 mg twice daily to 1000 mg twice daily. Start empagliflozin 10 mg once daily.
    Continue lisinopril 10 mg daily. Stop glibenclamide due to hypoglycaemia. Allergic to penicillin (rash).
    Refer to podiatry. Repeat HbA1c in 3 months. Review in clinic in 6 weeks.
  NOTE

  # What small models write instead of leaving a field empty, as the instructions ask.
  PLACEHOLDER = /\A(n\/?a|none( known)?|nil|null|unknown|not (specified|stated|given|known)|tbd|requested|nkda|no known( drug)? allergies)\.?\z/i

  # Asks the model, then cleans its reply: the schema fixes the shape, but not what goes in it.
  def self.extract(note, **)
    clean(new(**).ask(note).parsed)
  end

  def self.result_for(note)
    extract(note)
  end

  def self.clean(data)
    case data
    when Hash then data.transform_values { |value| clean(value) }.then { |hash| hash.key?("allergies") ? hash.merge("allergies" => hash["allergies"].compact_blank) : hash }
    when Array then data.map { |value| clean(value) }
    when String then data.strip.match?(PLACEHOLDER) ? "" : data.strip
    else data
    end
  end
end
