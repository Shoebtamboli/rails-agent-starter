# Rails Agent Starter

A starter for AI agent apps on Rails 8 and [RubyLLM](https://rubyllm.com) 2.2: a ChatGPT-style chat with tools, MCP connectors, approvals and a plan mode. Fork it, plug in a model, and add your own business logic.

![A chat using the Microsoft Learn connector: two tool calls, then a formatted answer with a comparison table](docs/screenshot.jpg)

- **Any model**: Anthropic, OpenAI, Gemini, and the other providers RubyLLM supports, plus your own OpenAI-compatible servers (vLLM, LM Studio, Ollama, LiteLLM).
- **Connectors**: add MCP servers in the UI, and chats can use their tools.
- **Skills**: bundles of instructions and tools, switched on per chat.
- **Modes**: Auto, Manual (approve each tool call), and Plan (approve a plan first).
- **Accounts**: sign-up, sign-in and password reset (Rails 8 built-in auth). Chats and connectors belong to the user who created them.
- **Settings**: account (email, password, devices, delete), usage, connectors, skills and models, under the account menu at the bottom of the sidebar.
- **Usage**: tokens and cost per model and per chat, so users see what they spend.
- **Limits for public sign-ups**: a monthly budget per user on your API keys, a message rate limit, and connectors restricted to public servers in production.
- **Starter prompts** that show each feature in one click, and a ready-made docs connector that needs no account.
- **Context**: a ring by the send button shows how full the model's context window is, and long chats are summarized automatically, with a divider marking where.
- **Web search**: a Search toggle in the composer for models whose provider offers hosted search (Anthropic, OpenAI, Gemini, xAI, OpenRouter), with the sources shown under the reply.
- **Code execution**: a Code toggle lets the model run Ruby, Python or shell in a sandbox on your own machine, with no network and CPU and time limits. Charts and files it writes come back in the chat.
- **Chat controls**: Stop a reply mid-stream (what was written is kept), copy or regenerate replies, rename chats, and automatic titles after the first reply (`auto_title` in `config/llm.yml`; one short extra request to the chat's model).
- **Attachments, voice input, streaming replies, markdown**, light and dark themes, works on mobile.

## Quick start

Requires Ruby 3.3 or newer and SQLite. `.ruby-version` names the Ruby that Docker and CI use; if your version manager complains it isn't installed, point it at any 3.3+ you have (for example `rbenv local 3.4.7`).

```bash
git clone <this repo> my_app && cd my_app
bin/setup
```

`bin/setup` installs gems, creates the database, loads the model registry, and starts the server at http://localhost:3000. Sign in with the development account in `db/seeds.rb`, or create one (sign-ups are open in development).

Then connect a model. The new-chat page walks you through it; no restart needed:

- **Paste an API key** (OpenAI, Anthropic, Gemini, DeepSeek, Mistral, OpenRouter, xAI). It's stored encrypted and used only for your chats.
- **Or run a model locally.** Start [Ollama](https://ollama.com) (`ollama pull llama3.2`) or LM Studio's server, and the app finds it.

To give everyone a model, set server-wide keys instead, in `bin/rails credentials:edit` (`anthropic_api_key: ...`) or environment variables (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, …), then restart.

## Models — `config/llm.yml`

```yaml
shared:
  default_model: claude-sonnet-5

  # Curate the picker as "provider:model_id". Empty = everything with a key.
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

Endpoint models show up in the picker under the endpoint's name, and requests go through `/v1/chat/completions`, which every common local server implements. Models a server stops listing are hidden from the picker on the next sync.

**Where models come from**, in order of precedence for a chat:

1. **The user's own keys** (Settings → Models), applied through a RubyLLM context, so they never leak into other users' chats.
2. **Server-wide keys** from credentials or ENV. The provider list lives in `config/initializers/ruby_llm.rb`; add any provider RubyLLM supports.
3. **Endpoints**: yours from `config/llm.yml`, plus Ollama (`localhost:11434`) and LM Studio (`localhost:1234`), which are always checked. Point them elsewhere with `OLLAMA_API_BASE` / `LM_STUDIO_API_BASE`, e.g. from a container.

Local servers are detected when someone opens a new chat with no models available, from **Check servers** in Settings → Models, and by `bin/rails llm:sync_endpoints`. RubyLLM caches the model registry in memory per process, so a sync reloads it, and `Chat#prepare` reloads it in the job worker if a chat's model isn't there yet.

## Accounts

Built on Rails 8's authentication generator, with no extra gems: users, database-backed sessions, password reset, and `Current.user`. Every chat and connector lookup goes through `Current.user`, so one user can't open, message, approve tools in, or attach another user's chats and connectors.

- **Sign-ups** are open by default except in production. Set `ALLOW_SIGNUPS=true` to open them in production, or keep them closed and create users yourself:

  ```bash
  bin/rails runner 'User.create!(email_address: "you@example.com", password: "a long password").add_starter_connectors'
  ```

- **Passwords** need at least 10 characters (`app/models/user.rb`).
- **Password reset** sends an email. In development nothing is sent: the email, link included, is written to `log/development.log`, and http://localhost:3000/rails/mailers/passwords_mailer/reset previews it with a working link for the first user. In production, set `config.action_mailer.default_url_options` and SMTP settings in `config/environments/production.rb`.
- **Settings → Account** lets users change their email or password and sign out of other devices; all of these need the current password. Deleting the account also needs it, and removes the user's chats, connectors and usage.
- **Roles, teams or OAuth sign-in** are business logic: add them on top of `User`.

## Usage

**Settings → Usage** shows requests, input and output tokens, and cost for the last 30 days or all time, broken down by model and by chat.

It reads RubyLLM's usage ledger (`ruby_llm_usages`), which stores one row for every provider request, including tool-call rounds, retries and failed attempts. `Chat#respond` runs inside `RubyLLM.with_usage_owner(user)`, so every row is attributed to a user. Deleting a chat keeps its usage rows, so totals never shrink. Costs come from RubyLLM's published prices; models without one, like your own endpoints, show — rather than $0. To bill users or enforce limits, query `user.ruby_llm_usages`; `UsageReport` in `app/models` shows how to sum it.

## Limits

Before you open sign-ups, check these. They protect your API keys and your network from other people's accounts.

| Limit | Default | Change it with |
|---|---|---|
| **Monthly budget**: what one user may spend on your server-wide keys per calendar month, in US dollars | $10 in production, none elsewhere | `monthly_budget` in `config/llm.yml`, or `LLM_MONTHLY_BUDGET` |
| **Message rate**: messages one user may send per minute | 20 | `messages_per_minute` in `config/llm.yml` |
| **Connector addresses**: whether connectors may point at private or local addresses | Allowed in development, blocked in production | `ALLOW_PRIVATE_CONNECTORS=true` |
| **Code execution**: whether models may run code on your server (it uses your CPU and isn't priced) | On in development, off in production | `CODE_EXECUTION=true`, and the sandbox's limits in `app/sandboxes/application_sandbox.rb` |

The budget only counts priced requests on your keys: a user's own keys (Settings → Models) and models on your own servers are never limited. When a user reaches it, the chat says so and points them to adding their own key, and Settings → Usage shows how much is left. Spending is read from the usage ledger, so rows recorded without a price (like your own endpoints) don't count.

The message rate uses Rails' `rate_limit`, which counts in the cache store (Solid Cache in production).

## Context

The ring next to the send button shows how much of the model's context window the chat's last request used (hover or tap it for the numbers). It reads the last request's input, cached and output tokens from the usage ledger, and the window from the model registry. It stays empty until the first reply.

When the last request used `summarize_at` of the window (`config/llm.yml`, default 0.75), the chat first asks its model to summarize everything before the latest user turn (one extra request, on the user's usage). From then on the model gets the summary as instructions plus only the newer messages. The transcript keeps every message; a divider marks where the summary starts, and clicking it shows the summary. Remove `summarize_at` to turn this off.

The trimming lives in `Chat#eager_load_messages` (`app/models/chat/summarizable.rb`), which overrides the RubyLLM method that loads a chat's messages for each request; `ChatTest` fails if a RubyLLM upgrade changes that.

Ollama runs models with a smaller context than the maximum `/api/show` reports unless you raise `num_ctx` (or `OLLAMA_CONTEXT_LENGTH`), so a local chat can run out before the ring fills up.

## Web search

The composer's **Search** toggle appears only when the selected model can search the web through its provider (`chat.with_provider_tools(:web_search)`). Support depends on the provider's protocol, not the model, so `WebSearch.supported?` in `app/models/web_search.rb` asks the protocol RubyLLM would use. Today that covers Anthropic, OpenAI, Gemini, xAI and OpenRouter, while Mistral, DeepSeek and your own servers have no hosted search. Sources the model cites show as links under its reply.

The search runs at the provider, so it's never paused by Manual mode, and the provider bills it separately from tokens.

## Code execution — `app/sandboxes`

The composer's **Code** toggle gives the model RubyLLM's `run_code` tool ([docs](https://rubyllm.com/code-execution/)). Each call runs in a fresh folder inside a sandbox from the [mxc](https://crmne.github.io/mxc/) gem: it can read system programs and libraries and the chat's attachments, write only its own folder, and has no network. `ApplicationSandbox` stops it after 60 seconds or 30 seconds of CPU, and caps memory at 1 GB where the OS allows. Files it writes (a chart, a CSV) come back under the result: images inline, everything else as a download. Each run is listed under Settings → Usage as code runs and sandbox seconds, not as a model.

It's on in development and off in production unless you set `CODE_EXECUTION=true` (`code_execution` in `config/llm.yml` also sets the languages and Python packages). A host that can't start a sandbox hides the toggle and logs why, instead of failing to boot.

| Host | What you need |
|---|---|
| **macOS** | Nothing: mxc uses Seatbelt. Ruby and shell run; Python doesn't, because RubyLLM looks for `/usr/bin/python3`, which is Apple's stub and can't load inside the sandbox. |
| **Linux** | `sudo apt-get install bubblewrap`. On Ubuntu 23.10 and later also allow it to create user namespaces with an AppArmor profile; see RubyLLM's [sandboxes guide](https://rubyllm.com/sandboxes/). Python runs from `/usr/bin/python3`, and `python:` packages in `config/llm.yml` install from PyPI on first use. |
| **Docker / Kamal** | Docker's default seccomp profile blocks Bubblewrap. Either set `backend :landlock` in `ApplicationSandbox` (Linux 6.2+, no network, so prebuild Python packages and pass `virtualenv:`), or follow mxc's [Running in Docker](https://crmne.github.io/mxc/running-in-docker/) guide to run jobs in their own container with a seccomp profile for Bubblewrap. |

Change what code may reach (folders, hosts, limits) in `app/sandboxes/application_sandbox.rb`. Wider sandboxes the model can ask for, one approved call at a time, are RubyLLM's `escalate_to:`.

## Starter prompts and connectors — `config/starter.yml`

What a brand-new user starts with:

- **Connectors** added to every new account. The default is Microsoft Learn's public MCP server, which the "Ask the Microsoft docs" suggestion uses; users add more from **Connectors → Browse directory**. Starter connectors start switched off in each chat.
- **Suggestions** under an empty chat. Clicking one fills in the message *and* its settings (skills, connectors, mode, or opens the file picker) without sending it. A suggestion is hidden when a skill or connector it needs isn't available.

```yaml
prompts:
  - title: Plan a three-day trip
    feature: Plan mode
    prompt: Plan a three-day trip to Lisbon for someone who likes food and history.
    mode: plan
```

Replace them with suggestions for your own app's skills and tools.

## Modes

Pick one in the composer; it's saved per chat.

| Mode | What happens |
|---|---|
| **Auto** | Tools run as soon as the model calls them. |
| **Manual** | Every tool call — skill tools, connector tools and code runs — pauses with Approve/Deny buttons. Denials go back to the model. |
| **Plan** | Only read-only tools are available (so no code runs), and the model replies with a plan. **Approve plan** switches the chat to Auto and carries it out. |

Read-only tools are MCP tools whose server marks them `readOnlyHint`, and Ruby tools that call `read_only` (see below).

## Skills — `app/skills`

A skill is a folder with a `SKILL.md`: YAML frontmatter, then instructions for the model.

```markdown
---
name: Order support
description: Answers questions about customers' orders.
tools: [lookup_order]
---
When the user mentions an order, look it up with the lookup_order tool
before answering. Never guess an order's status.
```

`tools:` names classes in `app/tools` by file name (`LookupOrder` below). The template ships with no skills, so `app/skills` is yours to fill. Skills appear in the composer's **Skills** menu automatically; nothing to register.

## Tools — `app/tools`

Tools are RubyLLM tools. Inherit from `ApplicationTool`:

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

Then list it in a skill's `tools:`. Treat every argument as untrusted input, and return `{ error: ... }` for failures the model can recover from.

## Connectors — MCP servers

**Connectors → Add connector**, enter a Streamable HTTP URL and an optional bearer token (stored encrypted). **Test** lists the server's tools.

**Connectors → Browse directory** lists ready-made servers to add with one click, none of which needs an account: 12 docs and search servers run by their vendors (Microsoft Learn, AWS Knowledge, Cloudflare Docs, Context7, DeepWiki, Exa Search, Hugging Face, Wolfram, Astro, Svelte, GitMCP, Javadocs) and 129 public-data servers (arXiv, PubMed, NOAA weather, Congress.gov, World Bank, Wikipedia and more) hosted by [cyanheads](https://github.com/cyanheads). Edit `config/connector_directory.yml` to offer your own.

Servers that need an account work two ways:

- **OAuth sign-in** (leave the token blank): when the server answers 401, the connector shows **Sign in**. RubyLLM finds the server's authorization server, registers this app as a client, and stores each user's tokens encrypted in `ruby_llm_mcp_credentials`, refreshing them as needed. The callback URL is fixed at `/settings/connectors/sign_in/callback`, because the client registration is shared by all users of a server. Removing a connector deletes the user's tokens for it.
- **Bearer token**: for servers that give you an API key instead.

Turn a connector on per chat from the composer's **Connectors** menu. Tool names are prefixed with the connector name to avoid clashes.

In production, connectors must use HTTPS and point to a public server: localhost, private networks and cloud metadata addresses are refused when the connector is saved and again before each connection, so one user can't use the app to reach your internal services. Set `ALLOW_PRIVATE_CONNECTORS=true` if you deploy for a trusted team with MCP servers on your own network. Local `stdio` servers aren't exposed in the UI on purpose, because they run commands on your server. Define them in code with `RubyLLM.mcp(command: ...)` if you need them.

## Attachments and voice

- **Attachments**: up to 25 MB each (`MAX_ATTACHMENT_SIZE` in `ApplicationController`), stored with Active Storage. What a model can read depends on the provider.
- **Voice**: the mic uses the browser's Web Speech API to dictate into the message box. Works in Chrome, Edge and Safari; the button is hidden where it isn't supported.

## Where your code goes

| You want to… | Look at |
|---|---|
| Let the model do something | `app/tools/` |
| Package instructions + tools | `app/skills/` |
| Change what model-written code can reach | `app/sandboxes/application_sandbox.rb` |
| Change how a chat is assembled (tools, MCP, instructions, routing) | `Chat#prepare` in `app/models/chat/configurable.rb` |
| Change the run loop, streaming, error handling | `Chat#respond` in `app/models/chat/respondable.rb` |
| Change the composer | `app/views/chats/_composer.html.erb` |
| Add roles, teams, or what a user can see | `app/models/user.rb` and the `Current.user` lookups in the controllers |

RubyLLM's [docs](https://rubyllm.com) cover agents, structured output, embeddings and more. `app/agents`, `app/schemas` and `app/prompts` are ready for them.

## Tests

```bash
bin/rails test
```

The tests cover modes, approvals, skills, connector addresses, budgets, sign-up and sign-in, keeping each user's data separate, and every page, without calling a model. CI runs them on Ruby 3.3, 3.4 and the version in `.ruby-version`.

## Deploying

The app is a standard Rails 8 app: SQLite, Solid Queue for jobs, Solid Cable for streaming, Kamal config in `config/deploy.yml`. Decide on `ALLOW_SIGNUPS`, review the [limits](#limits), and configure email for password reset (with `MAIL_FROM` as the sender) before going live. Run `bin/rails credentials:edit` once to create your own credentials and `config/master.key`, and keep the key out of git. Connector tokens use keys derived from `secret_key_base` unless you run `bin/rails db:encryption:init` and store your own.

## License

[MIT](LICENSE)
