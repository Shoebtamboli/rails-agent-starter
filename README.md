# Rails Agent Starter

[![CI](https://github.com/Shoebtamboli/rails-agent-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/Shoebtamboli/rails-agent-starter/actions/workflows/ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A ChatGPT-style app for building AI agents on **Rails 8** and **[RubyLLM](https://rubyllm.com) 2.2**. It has chat, tools, MCP connectors, approvals, scheduled tasks, memory, code execution, accounts and an admin page. Start a project from it, connect a model, and add your own business logic. It runs on SQLite, with no Redis, Node or JavaScript build.

![A chat using the Microsoft Learn connector: two tool calls, then an answer with a comparison table. The sidebar has Search chats, Agents and Scheduled; the composer has Skills, Connectors and the Auto, Manual and Plan modes.](docs/screenshot.jpg)

## Features

- **Any model:** 18 providers with just an API key, or your own server (Ollama, LM Studio, vLLM). Replies stream, with thinking, web search, attachments and voice input.
- **Tools, skills and agents:** plain Ruby classes and Markdown files, each with a small example to copy.
- **Connectors:** any MCP server, with sign-in, and a directory of 166 to pick from. Google Drive is built in, read-only.
- **You stay in control:** Auto runs tools right away, Manual asks first, and Plan proposes a plan before acting.
- **Code execution** in a sandbox.
- **Scheduled tasks,** chat search, and memory that users can see and delete.
- **Ready for real users:** accounts, budgets, rate limits, usage and cost, and an admin page.

## Quick start

You need Ruby 3.3 or newer and SQLite. For your own project, click **Use this template** on GitHub and clone the repository it makes. To try it first:

```bash
git clone https://github.com/Shoebtamboli/rails-agent-starter.git my_app
cd my_app
bin/setup
```

Open http://localhost:3000 and sign in as `dev@example.com` with password `dev-password-123`. Then connect a model:

- **Paste an API key** on the new-chat page, or
- **start [Ollama](https://ollama.com)** (`ollama pull llama3.2`), and the app finds it.

> If your version manager doesn't have the Ruby in `.ruby-version`, any Ruby 3.3+ works (for example `rbenv local 3.4.7`).

## Make it yours

Add a tool in `app/tools`, and the model can call it:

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

List it in a skill, and the skill shows up in the composer:

```markdown
---
name: Order support
description: Answers questions about customers' orders.
tools: [lookup_order]
---
When the user mentions an order, look it up before answering.
```

Models, limits and defaults are in `config/llm.yml`.

## Documentation

| Guide | What's in it |
|---|---|
| [Make it yours](docs/customizing.md) | Tools, skills, agents, starter prompts, and where to change the rest |
| [Models and chat](docs/chat.md) | Models and keys, modes, code execution, scheduled tasks, search, memory |
| [Connectors and Google Drive](docs/connectors.md) | Adding MCP servers, sign-in, the directory, Google setup |
| [Running it for real users](docs/production.md) | Deployment checklist, environment variables, accounts, limits, admin, security |

**Before you deploy,** read the [checklist](docs/production.md#deploying): HTTPS is off until you turn it on, as in any new Rails app.

## Contributing

Run the tests with `bin/rails test`; they never call a model. Bug reports and pull requests are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Report security problems privately, as [SECURITY.md](SECURITY.md) describes.

## License

[MIT](LICENSE)
