# Running it for real users

Deploying, accounts, limits, the admin page and security.

## Deploying

It's a standard Rails 8 app: SQLite, Solid Queue for jobs, Solid Cable for live updates, and Kamal. Before going live:

1. **Credentials:** run `bin/rails credentials:edit` to create your own credentials and `config/master.key`. Keep the key out of git.
2. **Server:** put your server, registry and domain in `config/deploy.yml`.
3. **HTTPS:** turn on `config.assume_ssl` and `config.force_ssl` in `config/environments/production.rb`. They're off, as in a new Rails app; without them, sign-in cookies can travel unencrypted. Set `config.hosts` to your domain there too.
4. **Email:** set `MAIL_FROM`, the mailer's `default_url_options` and SMTP, or sign-up confirmation and password reset won't arrive.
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
| `VERIFY_EMAILS` | `false` lets new accounts sign in without confirming their email |
| `ALLOW_PRIVATE_CONNECTORS` | `true` lets connectors reach private addresses |
| `CODE_EXECUTION` | `true` or `false` switches code execution on or off |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | Turn on [Google Drive](connectors.md#google-drive) |
| `MAIL_FROM` | Sender of the app's emails |
| `SOLID_QUEUE_IN_PUMA` | Any value runs background jobs inside the web server |
| `JOB_CONCURRENCY` | Number of job worker processes |

## Accounts and limits

Accounts use Rails 8's authentication generator, with no extra gems. Every chat, connector and key lookup goes through `Current.user`, so users can't see or act on each other's data.

- **Visitors** can see the new-chat page, including the names of the models you offer, but sending a message opens a sign-in window. To keep the app private, remove `allow_unauthenticated_access` from `ChatsController`.
- **Sign-ups** are open except in production. Set `ALLOW_SIGNUPS=true` to open them there, or create users yourself:

  ```bash
  bin/rails runner 'User.create!(email_address: "you@example.com", password: "a long password").add_starter_connectors'
  ```

- **Email confirmation:** in production, people who sign up must open a link sent to their address before they can sign in. Signing in before that sends a new link. Accounts you create yourself don't need it, and changing the address later isn't checked. It's off in development; start with `VERIFY_EMAILS=true` to try it, and copy the link from the log.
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

To report a vulnerability, see [SECURITY.md](../SECURITY.md). What the starter does out of the box:

- **Content Security Policy:** scripts load only from the app, with a per-request nonce (`config/initializers/content_security_policy.rb`). If Active Storage serves files from a cloud bucket, add its host to `img_src`.
- **Rate limits** on sign-in, sign-up, password reset and account changes (10 per 3 minutes), on messages (20 per minute per user), and on calls that reach other servers: connector tests, connector sign-ins and model-server checks (10 per minute per user), and context breakdowns (20 per minute per user).
- **Encrypted at rest:** users' API keys, connector bearer tokens, and OAuth tokens for connectors and Google accounts.
- **Safe rendering:** model replies are rendered as markdown with raw HTML stripped, and links are limited to safe schemes.
- **Private logs:** message text, chat titles, agent input, scheduled prompts and chat searches are filtered from request logs, and job arguments aren't logged.
- **Private networks:** connectors can't reach private addresses in production (see [Connectors](connectors.md#connectors)).

**Where data goes.** Tell your users, if you have any:

- Messages, attached files, memories and tool results go to the provider of the chat's model. With a model on your own server, they stay there.
- What the model sends to a connector's tools goes to whoever runs that server. Many in the directory are run by third parties this project has no connection to.
- Messages, memories, scheduled prompts and files are stored unencrypted in your database and storage folder. Encrypt the disk, and protect your backups.
