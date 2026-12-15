# Rails Agent Starter

[![CI](https://github.com/Shoebtamboli/rails-agent-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/Shoebtamboli/rails-agent-starter/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A ChatGPT-style app for building AI agents on **Rails 8** and **[RubyLLM](https://rubyllm.com) 2.2**. It has chat, tools, MCP connectors, approvals, scheduled tasks, memory, code execution, accounts and an admin page. Start a project from it, connect a model, and add your own business logic. It runs on SQLite, with no Redis, Node or JavaScript build.

![A chat using the Microsoft Learn connector: two tool calls, then an answer with a comparison table. The sidebar has Search chats, Agents and Scheduled; the composer has Skills, Connectors and the Auto, Manual and Plan modes.](docs/screenshot.jpg)

**Contents:** [Features](#features) · [Quick start](#quick-start) · [Make it yours](#make-it-yours) · [Models](#models) · [Modes](#modes) · [Connectors](#connectors) · [Google Drive](#google-drive) · [Code execution](#code-execution) · [More features](#more-features) · [Accounts and limits](#accounts-and-limits) · [Security](#security) · [Tests](#tests) · [Deploying](#deploying) · [Contributing](#contributing)

## Features

**Chat**
- Works with any model: Anthropic, OpenAI, Gemini and the other providers RubyLLM supports, or your own server (Ollama, LM Studio, vLLM, LiteLLM).
- Replies stream in as markdown. You can stop, copy and regenerate them.
- **Think** asks reasoning models to think first, at an effort level you pick, and their thinking streams in live.
- Chats get a title automatically, and you can rename them. Search finds chats by title or message text.
- **Memory**, when a user switches it on, carries short facts about them from one chat to the next.
- Attach files, or dictate a message with your voice.
- A ring by the Send button shows how full the context window is; click it for a breakdown by messages, tools, system prompt and free space, for any model. Long chats are summarized automatically.
- Prompt caching makes long chats cheaper on providers that need it asked for.
- Web search, switched on per chat, and code execution, used by the model when a task needs it.
- A sidebar that collapses to a rail, light and dark themes, and it works on mobile.

**Agents**
- **Tools** are Ruby classes, and **skills** bundle instructions with tools.
- **Agents** do one job with a fixed setup. The **Agents** page in the sidebar lists them and lets you try each one.
- **Scheduled tasks** run a prompt every hour, day, weekday or week, each time as a new chat.
- **Connectors** add any MCP server's tools, with OAuth sign-in when a server needs it. A built-in directory lists 166 servers: 141 that need no account, 24 services you sign in to, such as Notion, Linear, Jira, Stripe and Figma, and GitHub with a token.
- **Google Drive**: users connect their own Google account, and chats can search and read their Drive files, read-only.
- **Modes**: Auto runs tools right away, Manual asks before each one, and Plan proposes a plan first.

**Ready for real users**
- Sign-up, sign-in and password reset, using Rails 8's built-in authentication.
- Every chat, connector and key belongs to one user.
- **Preferences** per user: a default model and mode for new chats, and instructions sent with every chat.
- Usage and cost per model and per chat.
- An **admin page** with users, spending, a budget for each user, and failed jobs.
- A monthly budget per user, rate limits, and a Content Security Policy.

## Quick start

You need Ruby 3.3 or newer and SQLite.

```bash
git clone https://github.com/Shoebtamboli/rails-agent-starter.git my_app
cd my_app
bin/setup
```

For your own project, click **Use this template** on GitHub instead, and clone the repository it makes: you get a clean history.

`bin/setup` installs gems, creates the database and starts the app at http://localhost:3000. Sign in as `dev@example.com` with password `dev-password-123` (from `db/seeds.rb`), or sign up. The dev account comes with the 12 Docs & Search connectors from the directory, so seeding contacts those servers once.

> `.ruby-version` names the Ruby that Docker and CI use. If your version manager says it isn't installed, any Ruby 3.3+ works (for example `rbenv local 3.4.7`).

**Then connect a model.** The new-chat page walks you through it, with no restart needed:

- **Paste an API key** for any of the 18 providers RubyLLM supports with just a key: OpenAI, Anthropic, Google Gemini, Mistral, DeepSeek, xAI, OpenRouter, Perplexity, Cohere, Z.ai, Ollama Cloud and more. It's stored encrypted and used only for your chats. Azure, Bedrock and Vertex AI need cloud settings, so configure those in `config/initializers/ruby_llm.rb`.
- **Or run a model on your machine.** Start [Ollama](https://ollama.com) (`ollama pull llama3.2`) or LM Studio's server, and the app finds it. Small models that always think, such as Qwen, can take minutes to answer even a short message.

To give every user a model, set server-wide keys instead. Use `bin/rails credentials:edit` (`anthropic_api_key: ...`) or environment variables (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, …), then restart.

## Make it yours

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

### Tools — `app/tools`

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

### Skills — `app/skills`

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

### Agents — `app/agents`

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

### Starter prompts — `config/starter.yml`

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

## Models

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

## Connectors

Connectors are MCP servers, reached over Streamable HTTP.

- **Add one:** Connectors → **Add connector**, then enter its URL and an optional bearer token (stored encrypted). **Test** lists its tools.
- **Or pick one:** Connectors → **Browse directory** lists 166 servers:
  - 12 docs and search servers run by their vendors (Microsoft Learn, AWS Knowledge, Cloudflare Docs, Context7, DeepWiki, Exa Search, Hugging Face, Wolfram, Astro, Svelte, GitMCP, Javadocs).
  - 129 public-data servers (arXiv, PubMed, NOAA weather, Congress.gov, World Bank, Wikipedia and more), hosted by [cyanheads](https://github.com/cyanheads).
  - 24 services run by their vendors that need the user's own account, marked **Sign in**: Notion, Linear, Atlassian (Jira and Confluence), Airtable, monday.com, Todoist, Dropbox, Granola, Fireflies, Intercom, Canva, Figma, Webflow, Zapier, Sentry, Vercel, Cloudflare, Netlify, Supabase, Neon, Prisma, Stripe, PayPal and Square. **Add** takes the user straight to **Sign in**. Each server offers dynamic client registration, so RubyLLM registers the app with it and nothing needs setting up first. Asana, Box, HubSpot and Slack aren't listed: their servers need an OAuth client registered for your app in advance.
  - **GitHub**, marked **Token**: GitHub's server takes a personal access token instead of sign-in. **Add** opens the connector form filled in, with a link to create the token on github.com.
- **Use it:** switch it on per chat from the composer's **Connectors** menu. Tool names get the connector's name as a prefix, so they don't clash.

**Servers that need an account** work in one of two ways:

- **OAuth sign-in** (leave the token blank). When the server answers 401, the connector shows **Sign in**. RubyLLM registers the app with the server's authorization server and stores each user's tokens encrypted. The callback URL is always `/settings/connectors/sign_in/callback`, because all users of a server share one client registration. Removing a connector, or changing its URL, deletes the user's tokens for it.
- **Bearer token**, for servers that give you an API key.

**In production**, connectors must use HTTPS and point at a public server. Localhost, private networks and cloud metadata addresses are refused, both when a connector is saved and before each connection. That stops one user from reaching your internal services through the app. Set `ALLOW_PRIVATE_CONNECTORS=true` if you deploy for a trusted team with MCP servers on your own network.

Local `stdio` servers aren't offered in the UI on purpose, because they run commands on your server. If you need one, define it in code with `RubyLLM.mcp(command: ...)`.

## Google Drive

Users can connect their own Google account in Settings → Connectors, then switch **Google Drive** on per chat from the composer's **Connectors** menu. The model gets two read-only tools:

- `google_drive_search` finds files by name or contents.
- `google_drive_read` reads one as text: Google Docs and Slides as plain text, Sheets as CSV, and text files as they are, cut at 40,000 characters. PDFs, images and other files come back as a link instead.

Being read-only, the tools stay available in Plan mode. Manual mode asks before each call. Each chat's tools use its own user's account, and tokens are stored encrypted. **Disconnect** revokes access at Google too.

**Setting it up (once, by whoever runs the app):**

1. In [Google Cloud Console](https://console.cloud.google.com/), create a project and enable the **Google Drive API**.
2. Set up the **OAuth consent screen** (Google Auth Platform) for **External** users, add the `.../auth/drive.readonly` scope, and add yourself and your testers as **test users**.
3. Create an **OAuth client ID** of type **Web application**. Add `http://localhost:3000/settings/google_account/callback` as an authorized redirect URI, plus your production URL's `/settings/google_account/callback`.
4. Put the client's id and secret in `bin/rails credentials:edit`:

   ```yaml
   google:
     client_id: 1234-abc.apps.googleusercontent.com
     client_secret: GOCSPX-...
   ```

   or in `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET`, then restart. Until then, the Connectors page says Google isn't set up.

**Before you open it to everyone:** `drive.readonly` is one of Google's *restricted* scopes.
- While your Google app's publishing status is **Testing**, it works for up to 100 test users, but their sign-in expires after 7 days and they connect again.
- To publish it for anyone, Google requires verification, including a security assessment for restricted scopes.
- If you only need files users pick or the app creates, the narrower `drive.file` scope avoids that review. Change `GoogleAccount::SCOPES`.

The code is in `app/models/google_account.rb` (OAuth and tokens), `app/models/google_drive.rb` (the Drive API) and `app/tools/google_drive_*.rb`.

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

## Accounts and limits

Accounts use Rails 8's authentication generator, with no extra gems. Every chat, connector and key lookup goes through `Current.user`, so users can't see or act on each other's data.

- **Sign-ups** are open except in production. Set `ALLOW_SIGNUPS=true` to open them there, or create users yourself:

  ```bash
  bin/rails runner 'User.create!(email_address: "you@example.com", password: "a long password").add_starter_connectors'
  ```

- **Passwords** need at least 10 characters.
- **Password reset** sends an email. In development nothing is sent; preview it at http://localhost:3000/rails/mailers/passwords_mailer/reset. In production, set `MAIL_FROM`, `config.action_mailer.default_url_options` and your SMTP settings.
- **Settings → Account** changes the email or password and signs out other devices. Each of these, and deleting the account, needs the current password.
- **Settings → Preferences** sets a default model and mode for the user's new chats, and up to 2,000 characters of instructions sent with every one of their chats, before skill and plan instructions.

### Admin page

**Admin**, in the account menu, lists users with their chat count and this month's spending on the app's keys, and sets a budget for one user in place of the default. In production it also lists failed background jobs, to retry or discard. It never shows what people write. Only admins see it, and only someone with server access can make one (the development account already is):

```bash
bin/rails runner 'User.find_by!(email_address: "you@example.com").update!(admin: true)'
```

### Usage

**Settings → Usage** shows requests, tokens and cost for the last 30 days or all time, by model and by chat. It reads RubyLLM's usage ledger (`ruby_llm_usages`): one row per provider request, including tool rounds, retries and failures. Each row belongs to a user, and deleting a chat keeps its rows. Models without a published price, like your own servers, show "—" rather than $0. `UsageReport` in `app/models` shows how to add rows up, for billing or your own limits.

### Limits

Check these before you open sign-ups. They protect your API keys and your network from other people's accounts.

| Limit | Default | Change it with |
|---|---|---|
| **Monthly budget**: what one user may spend on your server-wide keys, in US dollars | $10 in production, none elsewhere | `monthly_budget` in `config/llm.yml`, or `LLM_MONTHLY_BUDGET`; per user on the admin page |
| **Message rate**: messages one user may send per minute | 20 | `messages_per_minute` in `config/llm.yml` |
| **Connector addresses**: whether connectors may point at private or local addresses | Allowed in development, blocked in production | `ALLOW_PRIVATE_CONNECTORS=true` |
| **Code execution**: whether models may run code on your server (it uses your CPU and isn't priced) | On in development, off in production | `CODE_EXECUTION=true`; limits in `app/sandboxes/application_sandbox.rb` |

The budget counts only priced requests on your keys. A user's own keys and your own servers are never limited. When a user reaches the budget, the chat tells them and points them to adding their own key.

## Security

To report a vulnerability, see [SECURITY.md](SECURITY.md). What the starter does out of the box:

- **Content Security Policy:** scripts load only from the app, with a per-request nonce (`config/initializers/content_security_policy.rb`). If Active Storage serves files from a cloud bucket, add its host to `img_src`.
- **Rate limits** on sign-in, sign-up, password reset and account changes (10 per 3 minutes), on messages (20 per minute per user), and on calls that reach other servers: connector tests, connector sign-ins and model-server checks (10 per minute per user), and context breakdowns (20 per minute per user).
- **Encrypted at rest:** users' API keys, connector bearer tokens, and OAuth tokens for connectors and Google accounts.
- **Safe rendering:** model replies are rendered as markdown with raw HTML stripped, and links are limited to safe schemes.
- **Private logs:** message text, chat titles, agent input, scheduled prompts and chat searches are filtered from request logs, and job arguments aren't logged.
- **Private networks:** connectors can't reach private addresses in production (see [Connectors](#connectors)).

**Where data goes.** Tell your users, if you have any:

- Messages, attached files, memories and tool results go to the provider of the chat's model. With a model on your own server, they stay there.
- What the model sends to a connector's tools goes to whoever runs that server. Many in the directory are run by third parties this project has no connection to.
- Messages, memories, scheduled prompts and files are stored unencrypted in your database and storage folder. Encrypt the disk, and protect your backups.

## Tests

```bash
bin/rails test
```

The tests cover modes, approvals, skills, connectors, budgets, accounts, keeping each user's data separate, and every page, all without calling a model. The agent's test shows how: `RubyLLM::TestHelper` scripts the model's replies, tool calls included. CI runs them on Ruby 3.3, 3.4 and the version in `.ruby-version`, along with RuboCop and Brakeman.

## Deploying

It's a standard Rails 8 app: SQLite, Solid Queue for jobs, Solid Cable for live updates, and Kamal. Before going live:

1. **Credentials:** run `bin/rails credentials:edit` to create your own credentials and `config/master.key`. Keep the key out of git.
2. **Server:** put your server, registry and domain in `config/deploy.yml`.
3. **HTTPS:** turn on `config.assume_ssl` and `config.force_ssl` in `config/environments/production.rb`. They're off, as in a new Rails app; without them, sign-in cookies can travel unencrypted. Set `config.hosts` to your domain there too.
4. **Email:** set `MAIL_FROM`, the mailer's `default_url_options` and SMTP, or password reset won't arrive.
5. **Access:** decide on `ALLOW_SIGNUPS`, and review the [limits](#limits).
6. **Jobs:** keep `SOLID_QUEUE_IN_PUMA` set, as `config/deploy.yml` does, or run `bin/jobs` separately. Without either, chats don't answer and scheduled tasks don't run.
7. **Models:** after the first deploy, run `bin/rails ruby_llm:load_models`, and `bin/rails llm:sync_endpoints` if you have your own model servers.
8. **Your account:** create it, then [make it an admin](#admin-page).
9. **Backups:** everything is in `storage/`: the databases and uploaded files. Back it up.
10. **Encryption keys** (optional): run `bin/rails db:encryption:init` and store the keys. Otherwise keys and tokens are encrypted with keys derived from `secret_key_base`, so changing that loses them.

### Environment variables

All are optional.

| Variable | What it does |
|---|---|
| `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GEMINI_API_KEY`, … | Server-wide keys, used for every user |
| `LLM_DEFAULT_MODEL` | Model for new chats |
| `LLM_MONTHLY_BUDGET` | Monthly budget per user, in US dollars |
| `OLLAMA_API_BASE`, `LM_STUDIO_API_BASE` | Where those servers are, if not on this machine |
| `ALLOW_SIGNUPS` | `true` lets anyone create an account |
| `ALLOW_PRIVATE_CONNECTORS` | `true` lets connectors reach private addresses |
| `CODE_EXECUTION` | `true` or `false` switches code execution on or off |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | Turn on [Google Drive](#google-drive) |
| `MAIL_FROM` | Sender of the app's emails |
| `SOLID_QUEUE_IN_PUMA` | Any value runs background jobs inside the web server |
| `JOB_CONCURRENCY` | Number of job worker processes |

## Contributing

Bug reports and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as [SECURITY.md](SECURITY.md) describes.

## License

[MIT](LICENSE)
