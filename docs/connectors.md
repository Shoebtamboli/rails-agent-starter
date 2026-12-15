# Connectors and Google Drive

Giving chats tools from MCP servers and from a user's Google Drive.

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
