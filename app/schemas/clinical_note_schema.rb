# Structured output for ClinicalNotesAgent. Every field is required (OpenAI's strict mode needs
# that): an empty string or list means the note doesn't say.
class ClinicalNoteSchema < Schematist::Schema
  string :summary, description: "One or two sentences: who the patient is and why they were seen"

  array :diagnoses, description: "Conditions the note states, in its own words" do
    object do
      string :name, description: "The condition as written in the note"
      string :status, enum: %w[active suspected resolved], description: "As the note describes it"
    end
  end

  array :medications, description: "Medications the note mentions" do
    object do
      string :name, description: "Drug name"
      string :dose, description: "Dose and frequency as written, such as '500 mg twice daily'; empty if not given"
      string :change, enum: %w[started stopped changed continued], description: "What this visit did to it"
    end
  end

  array :allergies, description: "Allergies the note records; empty if none are mentioned" do
    string
  end

  array :follow_ups, description: "Tests, referrals and appointments the note plans" do
    object do
      string :action, description: "What is planned, such as 'HbA1c in 3 months'"
      string :due, description: "When, as written in the note; empty if not given"
    end
  end
end
