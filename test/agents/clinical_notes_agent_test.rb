require "test_helper"

class ClinicalNotesAgentTest < ActiveSupport::TestCase
  include RubyLLM::TestHelper

  # Registered here, not as a fixture: a fixture would put it in every test's model picker.
  setup do
    RubyLLM::ActiveRecord::Model.create!(model_id: "medgemma2:e4b", provider: "openai", name: "medgemma2:e4b",
      capabilities: %w[streaming function_calling], modalities: { input: %w[text], output: %w[text] }, metadata: { endpoint: "ollama" })
    RubyLLM.models.load_from_store
  end

  test "runs on medgemma2 through the local Ollama endpoint, with no tools" do
    chat = ClinicalNotesAgent.new.chat

    assert_equal [ "medgemma2:e4b", "openai" ], [ chat.model.id, chat.model.provider.to_s ]
    assert_equal LlmEndpoint.find("ollama").api_base, ClinicalNotesAgent.context.call.config.openai_api_base
    assert_empty chat.tools, "a schema-constrained local model can't call tools"
    assert_equal "ClinicalNoteSchema", chat.schema[:name]
    assert_includes chat.messages.first.content, "Record only what the note states"
  end

  test "returns the note as structured data" do
    extraction = {
      summary: "58-year-old man seen for diabetes review.",
      diagnoses: [ { name: "Type 2 diabetes", status: "active" }, { name: "Peripheral neuropathy", status: "suspected" } ],
      medications: [ { name: "Empagliflozin", dose: "10 mg once daily", change: "started" } ],
      allergies: [ "Penicillin (rash)" ],
      follow_ups: [ { action: "Repeat HbA1c", due: "3 months" } ]
    }
    stub_replies extraction.to_json

    result = ClinicalNotesAgent.extract("Known type 2 diabetes. Query peripheral neuropathy. Start empagliflozin 10 mg once daily.")

    assert_equal extraction.deep_stringify_keys, result
  end

  test "placeholders a small model writes become empty values" do
    reply = {
      summary: "Diabetes review.", diagnoses: [],
      medications: [ { name: "Glibenclamide", dose: "not specified", change: "stopped" } ],
      allergies: [ "NKDA", "Penicillin (rash)", "none known" ],
      follow_ups: [ { action: "Referral to podiatry", due: "None" }, { action: "Repeat HbA1c", due: "3 months" } ]
    }
    stub_replies reply.to_json

    result = ClinicalNotesAgent.extract("...")

    assert_equal "", result["medications"].sole["dose"]
    assert_equal [ "Penicillin (rash)" ], result["allergies"]
    assert_equal [ "", "3 months" ], result["follow_ups"].pluck("due")
  end
end
