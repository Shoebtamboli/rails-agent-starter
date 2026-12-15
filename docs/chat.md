# Models and chat

How models, modes, code execution and the chat features work.

## Models

There are three ways to connect one:

- **A user's own API key,** pasted on the new-chat page or in Settings → Models, for any of the 18 providers RubyLLM supports with just a key. It's stored encrypted and used only for that user's chats.
- **A server-wide key,** for every user: `bin/rails credentials:edit` (`anthropic_api_key: ...`) or an environment variable (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, …), then restart. Azure, Bedrock and Vertex AI need cloud settings, so configure those in `config/initializers/ruby_llm.rb`.
- **A model on your own machine or server,** such as Ollama or LM Studio. Small models that always think, such as Qwen, can take minutes to answer even a short message.

Configure models in `config/llm.yml`:

```yaml
shared:
  default_model: claude-sonnet-5

  # Curate the picker as "provider:model_id". Leave empty to offer every model that has a key.
  models:
    - anthropic:claude-sonnet-5
    - openai:gpt-5.6

  # Your own OpenAI-compatible servers.
  endpoints:
    - name: local
      api_base: http://localhost:8000/v1
      api_key: optional
```

After adding endpoints, register their models:

```bash
bin/rails llm:sync_endpoints
```

A chat looks for keys in this order:

1. **The user's own keys** (Settings → Models). They apply only to that user's chats.
2. **Server-wide keys** from credentials or environment variables. The provider list is in `config/initializers/ruby_llm.rb`.
3. **Endpoints**: yours from `config/llm.yml`, plus Ollama (`localhost:11434`) and LM Studio (`localhost:1234`). Point those two elsewhere with `OLLAMA_API_BASE` and `LM_STUDIO_API_BASE`.

Endpoint models appear in the picker under the endpoint's name. The app looks for local servers when a new chat has no models, when you click **Check servers** in Settings → Models, and when you run `bin/rails llm:sync_endpoints`. Models a server stops listing are hidden on the next check.

## Modes

Pick a mode in the composer. It's saved per chat.

| Mode | What happens |
|---|---|
| **Auto** | Tools run as soon as the model calls them. |
| **Manual** | Every tool call (skill tools, connector tools and code runs) waits for **Approve** or **Deny**. Denials go back to the model. |
| **Plan** | Only read-only tools are available, so no code runs, and the model replies with a plan. **Approve plan** switches the chat to Auto and carries it out. |

Read-only tools are Ruby tools that call `read_only`, and MCP tools whose server marks them `readOnlyHint`.

## Code execution

Wherever code execution is on, every chat gives the model RubyLLM's [`run_code`](https://rubyllm.com/code-execution/) tool, and the model runs code when a task needs it. Manual mode asks before each run, and Plan mode has no `run_code`. Each run happens in a fresh folder inside a sandbox from the [mxc](https://crmne.github.io/mxc/) gem. A run:

- can read system programs and the chat's attachments, and write only to its own folder;
- has no network access;
- stops after 60 seconds, or 30 seconds of CPU, with memory capped at 1 GB where the OS allows it.

Files a run writes (a chart, a CSV) come back in the chat: images inline, anything else as a download. Settings → Usage counts runs and sandbox seconds.

Code execution is on in development and off in production unless you set `CODE_EXECUTION=true`. `code_execution` in `config/llm.yml` sets the languages and Python packages. A host that can't start a sandbox leaves the tool out and logs why.

| Host | What you need |
|---|---|
| **macOS** | Nothing. mxc uses Seatbelt. Ruby and shell run, but Python doesn't: RubyLLM uses `/usr/bin/python3`, Apple's stub, which can't load inside the sandbox. |
| **Linux** | `sudo apt-get install bubblewrap`. On Ubuntu 23.10 and later, also allow user namespaces with an AppArmor profile; see RubyLLM's [sandboxes guide](https://rubyllm.com/sandboxes/). Python runs, and the `python:` packages in `config/llm.yml` install on first use. |
| **Docker / Kamal** | Docker's default seccomp profile blocks Bubblewrap. Either set `backend :landlock` in `ApplicationSandbox` (Linux 6.2+, no network, so prebuild Python packages and pass `virtualenv:`), or follow mxc's [Running in Docker](https://crmne.github.io/mxc/running-in-docker/) guide. |

Change what code may reach (folders, hosts, limits) in `app/sandboxes/application_sandbox.rb`.

## More features

**Scheduled tasks.** The **Scheduled** page in the sidebar runs a prompt every hour, day, weekday or week, in the user's time zone. Each run is a new chat with the task's model, mode, skills and connectors, so budgets and usage work as usual. Scheduled runs have nobody watching: Auto uses the chosen tools without asking, and Manual stops at the first one until the user approves it in the chat. A run missed while the app was down happens once when it's back. A user can have 20 tasks (`ScheduledTask::MAX_PER_USER`). In production Solid Queue checks for due tasks every minute (`config/recurring.yml`), so its scheduler has to be running: `bin/jobs`, or `SOLID_QUEUE_IN_PUMA`. In development `rails server` checks itself (`config/application.rb`).

**Web search.** The composer's **Search** button appears when the selected model's provider offers hosted search: Anthropic, OpenAI, Gemini, xAI and OpenRouter. Sources show as links under the reply. The search runs at the provider, which bills it separately, and Manual mode doesn't pause it. Support is decided per provider in `app/models/web_search.rb`.

**Thinking.** The composer's **Think** button appears for models where RubyLLM can switch thinking on (Claude, GPT-5, Gemini and others whose registry entry lists an effort, budget or toggle). With Think on, a picker offers **Auto effort**, **Low**, **Medium** or **High**; a level the model doesn't list falls back to its default, so a request never fails over it. The model's thinking streams into an open **Thinking** box above the reply, which closes when the answer starts. Local models that always think, such as Qwen on Ollama, show their thinking too, but have no switch.

**Context and summaries.** The ring next to the Send button shows how much of the context window the last request used. Click it for a breakdown: messages, MCP tools, other tools, system prompt and summary, the share kept free for summarizing, and free space. It works with any model: parts are estimated from their text, then scaled to the token count the provider reported for the last request, so the total is exact and the split approximate (`ContextBreakdown` in `app/models`). It loads when opened, since counting MCP tools connects to their servers. When that reaches `summarize_at` (75% by default, in `config/llm.yml`), the chat first asks its model to summarize the older messages. That is one extra request, counted in the user's usage. From then on the model gets the summary plus only the newer messages. The transcript keeps everything, and a divider marks where the summary starts; click it to read the summary. The trimming is in `Chat#eager_load_messages` (`app/models/chat/summarizable.rb`).

> Ollama runs models with less context than they support unless you raise `num_ctx` (or `OLLAMA_CONTEXT_LENGTH`), so a local chat can run out before the ring fills up.

**Prompt caching.** With `prompt_caching: true` in `config/llm.yml` (the default), each request asks the provider to cache the conversation so far, so the next reply resends it at a discount. Anthropic only caches when asked; OpenAI, Gemini and DeepSeek cache on their own and ignore it. Cached tokens show in Settings → Usage.

**Chat controls.** **Stop** ends a reply mid-stream and keeps what was written. Replies can be copied or regenerated, and chats renamed. Titles are written after the first reply, with one short extra request to the chat's model; turn that off with `auto_title` in `config/llm.yml`. The button next to **New chat** collapses the sidebar to a rail, and the browser remembers it.

**Search.** **Search chats** in the sidebar finds chats whose title or messages contain every word, and opens the matching message. It uses `LIKE` (`app/models/chat/searchable.rb`), which is fine for thousands of messages per user; move to SQLite's FTS5 or your database's full-text search beyond that.

**Memory.** Off until a user switches it on in **Settings → Memory**. Then models that support tools can save short facts the user tells them with the `remember` tool, and delete them with `forget`. Up to 100 facts are sent in the system prompt of each of that user's chats, and the user can see, add and delete them. Manual mode asks before saving, and Plan mode can't save. The tool tells the model to save only what the user says, not what a web page or file asks for, but a model can be fooled: each save shows in the chat.

**Attachments and voice.** Files up to 25 MB are stored with Active Storage. Change the size limit, or allow only some file types, with `attachments` in `config/llm.yml`. What a model can read depends on its provider. The mic button dictates with the browser's Web Speech API, in Chrome, Edge and Safari. It's hidden where that isn't supported.
