# Make it yours

Where to change things, and how to add tools, skills, agents and starter prompts.

| You want to… | Look at |
|---|---|
| Let the model do something | `app/tools/` |
| Bundle instructions with tools | `app/skills/` |
| Set up a chat once, to call from a job or controller | `app/agents/`, with `app/prompts/` and `app/schemas/` |
| Change the suggestions and connectors new users get | `config/starter.yml` |
| Offer different servers in the connector directory | `config/connector_directory.yml` |
| Change what model-written code can reach | `app/sandboxes/application_sandbox.rb` |
| Change how a chat is put together (tools, MCP, instructions) | `Chat#prepare` in `app/models/chat/configurable.rb` |
| Change the system prompt (user instructions, skills, plan mode, summary) | `Chat#instructions` in the same file |
| Change the reply loop, streaming or error handling | `Chat#respond` in `app/models/chat/respondable.rb` |
| Change the message box | `app/views/chats/_composer.html.erb` |
| Add roles or teams | `app/models/user.rb`, and the `Current.user` lookups in the controllers |

Each of these folders ships with one small, tested example to copy: the `CurrentTime` tool, the **Dates and times** skill, and the `ClinicalNotesAgent` agent. RubyLLM's [docs](https://rubyllm.com) cover agents, structured output, embeddings and more.

## Tools — `app/tools`

A tool is a RubyLLM tool that inherits from `ApplicationTool`:

```ruby
class LookupOrder < ApplicationTool
  description "Finds an order by number. Use when the user mentions an order."
  parameter :number, description: "Order number, e.g. A-1042"
  read_only # keep it available in Plan mode

  def execute(number:)
    order = Order.find_by(number:)
    order ? order.slice(:number, :status, :total) : { error: "No order #{number}" }
  end
end
```

Treat every argument as untrusted input. Return `{ error: ... }` for failures the model can recover from.

## Skills — `app/skills`

A skill is a folder with a `SKILL.md` file: YAML frontmatter, then instructions for the model.

```markdown
---
name: Order support
description: Answers questions about customers' orders.
tools: [lookup_order]
---
When the user mentions an order, look it up with the lookup_order tool
before answering. Never guess an order's status.
```

`tools:` names classes in `app/tools` by file name. Skills show up in the composer's **Skills** menu on their own, with nothing to register. The example, `app/skills/dates`, has models check the date with `current_time` before answering.

## Agents — `app/agents`

An agent is a chat set up once as a class, to call from a job, a controller or the console, or to try from the **Agents** page in the sidebar. The example, `ClinicalNotesAgent`, is built for one model: it runs on MedGemma on your machine (`ollama pull medgemma2:e4b`), with no API key, and turns a clinical note into structured data — summary, diagnoses with their status, medications with what changed, allergies and follow-ups:

```ruby
ClinicalNotesAgent.extract(note)
# => { "summary" => "...", "diagnoses" => [{ "name" => "Type 2 diabetes", "status" => "active" }], "medications" => [...], ... }
```

It declares its `model` and a `context` pointing at the Ollama endpoint, and has no tools: with a JSON schema, Ollama limits the reply to the schema, so a local model can't call a tool anyway. Its instructions are in `app/prompts/clinical_notes_agent/instructions.txt.erb` and its schema is `ClinicalNoteSchema` in `app/schemas`. `extract` then cleans the reply in Ruby, turning placeholders like "N/A" or "NKDA" into empty values: a schema fixes the shape of a reply, not what goes in it. Its test uses `RubyLLM::TestHelper` to script the model's replies, so it runs without Ollama. Its output is extraction for a clinician to review, not medical advice; keep patient data on servers you're allowed to send it to.

**The Agents page** (`/agents`) lists every class in `app/agents` with nothing to register, and gives each one a page to try it:

- **Describe it** with class attributes on the agent: `summary`, `input_label`, `example_input` and `setup_hint`.
- **Run** works in a background job (`AgentRunJob`) and streams the result to that page only, through a signed stream for that user. Lists of objects show as tables, and the raw JSON is one click away.
- **Input and result aren't kept**, which matters for data like clinical notes. The result only goes to the page. The input is encrypted before it enters the job queue, where production keeps it until finished jobs are cleared (hourly), or until a failed job is discarded. Neither is logged in production. Usage is still recorded against the user.
- **Readiness:** an agent shows **Not set up**, with Run off, when its model isn't registered, its provider has no key, or its own server, such as Ollama, isn't answering.
- **Custom runs:** override `result_for(input)` when a reply needs more than parsing; `ClinicalNotesAgent` uses it to clean placeholders.

## Starter prompts — `config/starter.yml`

This file sets what a brand-new user starts with:

- **Connectors** added to every new account. The default is Microsoft Learn's public docs server.
- **Suggestions** shown under an empty chat. Clicking one fills in the message *and* its settings (skills, connectors, mode), without sending it. A suggestion is hidden when a skill or connector it needs is missing, or, with `run_code: true`, where models can't run code.

```yaml
prompts:
  - title: Plan a three-day trip
    feature: Plan mode
    prompt: Plan a three-day trip to Lisbon for someone who likes food and history.
    mode: plan
```

Restart the server after editing it.
