# Security policy

## Reporting a vulnerability

Please don't open a public issue. Report it privately on GitHub: the repository's **Security** tab → **Report a vulnerability**.

Include what's affected, how to reproduce it, and what an attacker could do with it.

## Supported versions

Only the latest `main` gets fixes. Once you've started an app from this starter, your copy is yours to patch: watch this repository's security advisories and apply the fixes that affect you.

## What counts

Reports are especially welcome for:

- one user reaching another user's chats, API keys or connectors;
- a connector reaching a private or local address in production;
- code from `run_code` escaping its sandbox;
- script running from a model reply, a tool result or an uploaded file;
- API keys or OAuth tokens leaking into logs, pages or other users' requests.

Out of scope:

- risks the docs leave to you, such as `ALLOW_PRIVATE_CONNECTORS=true` or opening sign-ups without [limits](docs/production.md#limits);
- bugs in Rails, RubyLLM or other dependencies. Please report those to their projects.

The protections the starter ships with are listed under [Security](docs/production.md#security).
