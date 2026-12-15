# Structured output for ActionItemsAgent: the reply is this JSON, parsed into a Hash.
# Every field is required because OpenAI's strict mode needs that; "unknown" is an empty string.
class ActionItemsSchema < Schematist::Schema
  array :items, description: "Every action item in the text, in the order they appear" do
    object do
      string :task, description: "What has to be done, as a short imperative sentence"
      string :owner, description: "Who will do it, as named in the text; empty when nobody is named"
      string :due, description: "Due date as YYYY-MM-DD, resolved from phrases like 'next Friday'; empty when none is given"
    end
  end
end
