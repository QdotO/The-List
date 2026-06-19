# thelist-agent

Mac-side queue + dispatcher for **The List**. The iOS app POSTs items here
over your Tailscale network; this service stores them in SQLite, routes
each task by category to a handler, optionally invokes a local LLM coding
agent (Copilot / Claude CLI), and can send iMessage notifications.

## Quick start

```bash
cd mac-agent
npm install
npm run init-token   # writes a bearer token into .env (copy it for the iOS app)
cp .env.example .env # if not already
# edit .env to set THELIST_AGENT_IMESSAGE_TO and THELIST_AGENT_CLI_BIN
npm run dev
```

The service listens on `http://0.0.0.0:8787` by default. From your phone
(also on the tailnet) you can reach it at:

```
http://<your-mac-tailscale-name>.<tailnet>.ts.net:8787
```

Find that hostname with `tailscale status` on the Mac.

## API

All `/tasks` endpoints require `Authorization: Bearer <token>`.

| Method | Path                           | Description                                       |
|--------|--------------------------------|---------------------------------------------------|
| GET    | `/healthz`                     | Liveness check (no auth).                         |
| POST   | `/tasks`                       | Enqueue a new task.                               |
| GET    | `/tasks`                       | List tasks. `?since=<iso>` for incremental sync.  |
| GET    | `/tasks/:id`                   | Fetch a single task.                              |
| PATCH  | `/tasks/:id`                   | Update status / result / error (used by handlers).|
| GET    | `/chief-of-staff/brief`        | Chief-of-Staff summary and browser-action candidates. |

### Sync contract

The iOS app is source of truth for app-facing lifecycle through `appStatus`
values `active`, `completed`, and `deleted`. The Mac queue keeps execution
lifecycle in `status` values `queued`, `running`, `done`, `failed`, and
`cancelled`; it does not use `status = deleted`. If the app mirrors
`completed` or `deleted` while work is queued or running, the queue row becomes
`cancelled`, preserving sync history and preventing a late dispatcher result
from reopening or overwriting the app's state.

### Task object

```jsonc
{
  "id": "uuid",
  "clientId": "ios-listitem-uuid",
  "title": "Buy milk",
  "notes": "",
  "category": "Grocery",
  "priority": 1,
  "expirationDate": null,
  "appStatus": "active | completed | deleted | unknown",
  "status": "queued | running | done | failed | cancelled",
  "result": null,
  "error": null,
  "submittedAt": "2026-04-26T15:00:00Z",
  "updatedAt": "2026-04-26T15:00:00Z",
  "startedAt": null,
  "finishedAt": null
}
```

## Chief of Staff integration

The Chief of Staff Codex thread can read the list through:

```bash
curl -H "Authorization: Bearer $THELIST_AGENT_TOKEN" \
  http://<your-mac-tailscale-name>.<tailnet>.ts.net:8787/chief-of-staff/brief
```

The response is tuned for agent use:

```jsonc
{
  "generatedAt": "2026-06-17T00:00:00.000Z",
  "summary": {
    "totalTracked": 12,
    "open": 3,
    "actionCandidates": 2,
    "byStatus": { "queued": 2, "running": 1, "done": 9 }
  },
  "openTasks": [
    {
      "id": "uuid",
      "title": "Order groceries",
      "category": "Grocery",
      "status": "queued",
      "suggestedChiefAction": "Use browser to build a cart from task details, then stop before checkout or purchase."
    }
  ],
  "actionCandidates": [],
  "recentCompleted": [],
  "safetyRules": [
    "Never submit purchases, payments, forms, messages, or destructive account changes without explicit user confirmation.",
    "Use browser actions only for concrete next steps linked to a listed task.",
    "Report exact tab/site state and stop when credentials, payment, or final submission is reached."
  ]
}
```

Suggested prompt to paste into the Chief of Staff thread:

```text
Use The List Mac agent as one source of live goals. When I ask for a daily scan or task help, call:
GET http://<mac-tailnet-host>:8787/chief-of-staff/brief
with Authorization: Bearer <THELIST_AGENT_TOKEN>.

Use `openTasks` to understand what I am trying to move forward. Use `actionCandidates` to decide where browser work can help. You may use Chrome/browser only for concrete next steps tied to a listed task. Do not submit purchases, payments, forms, messages, or destructive account changes without my explicit confirmation.
```

Optional query parameters:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `limit`   | `25`    | Max open/completed rows returned, 1-100. |
| `includeDone` | `false` | Include done tasks in `openTasks`; useful for full audits. |

## Dispatcher

A polling worker starts automatically alongside the HTTP server. It runs an
in-process loop (every 1500ms) that:

1. Selects the next eligible task with
   `SELECT ... WHERE status='queued' ORDER BY priority DESC, submitted_at ASC LIMIT 1`.
2. Atomically transitions it to `running` (sets `started_at`, `updated_at`).
3. Routes it to a category-specific handler (see `src/handlers/`).
4. On success, transitions to `done` with the handler's stdout stored in
   `result`. On error, transitions to `failed` with the error message + a
   short stack snippet stored in `error`.

Concurrency is intentionally serial: only one task is in flight at a time
(a simple in-process mutex). This keeps the local LLM CLI well-behaved.

### Handler routing

| Category   | Handler             | Behavior                                                                                  |
|------------|---------------------|-------------------------------------------------------------------------------------------|
| To-Do      | `todo.ts`           | Builds a prompt from title/notes/priority and calls the Copilot CLI. Returns its stdout.  |
| Note       | `note.ts`           | Acknowledges, optionally summarizes via the CLI; falls back to `Saved as note: <title>`.  |
| Reminder   | `reminder.ts`       | Sends an iMessage (title + optional expiration) to `THELIST_AGENT_IMESSAGE_TO`.           |
| Shopping   | `shopping.ts`       | Pulls related Shopping items from the last 7 days and asks the CLI for a consolidated list. |
| Grocery    | `grocery.ts`        | Same as Shopping but grouped by aisle.                                                    |
| Household  | `household.ts`      | Like To-Do, but also includes recent Shopping/Grocery items as supply context.            |

The `crossCategory.ts` helper (`gatherRelated`) is shared by Shopping,
Grocery, and Household. Unknown categories fall through to the To-Do handler.

### Integrations

- **Copilot CLI** (`src/integrations/copilotCli.ts`): `runCli(prompt, opts)`
  spawns `THELIST_AGENT_CLI_BIN`, pipes the prompt over stdin, captures
  stdout, kills on a 5-minute default timeout, and runs in a per-task working
  directory at `<dataDir>/runs/<taskId>/`. Throws "CLI not configured" if
  `THELIST_AGENT_CLI_BIN` is empty.
- **iMessage** (`src/integrations/imessage.ts`): `sendIMessage(body, to?)`
  shells out to `osascript` with an AppleScript that drives the Messages
  app. Throws "iMessage not configured" if neither argument nor
  `THELIST_AGENT_IMESSAGE_TO` is set.

## Auto-start at login (LaunchAgent)

Once you've configured `.env` and run a successful `npm run dev`, install
the LaunchAgent so the service starts automatically when you log in:

```bash
cd mac-agent
./launchd/install.sh
```

The installer:

1. Runs `npm run build` to produce `dist/server.js`.
2. Substitutes the absolute paths for `node`, `dist/server.js`, the
   working directory, and your `~/Library/Logs/` directory into
   `launchd/com.quincy.thelist-agent.plist`.
3. Writes the rendered plist to
   `~/Library/LaunchAgents/com.quincy.thelist-agent.plist`.
4. `launchctl bootstrap`s + `kickstart`s the service.

Logs land at:

- `~/Library/Logs/thelist-agent.log`
- `~/Library/Logs/thelist-agent.err.log`

To stop and uninstall:

```bash
./launchd/uninstall.sh
```

`KeepAlive` is configured to restart the service only on crash or
non-zero exit, so a clean `launchctl bootout` won't fight you.

## Tailscale tips

- Find your Mac's MagicDNS hostname with `tailscale status` on the Mac.
  It looks like `my-mac.your-tailnet.ts.net`.
- The service binds to `0.0.0.0` by default; Tailscale + the bearer
  token gate access. For stricter isolation, bind to `127.0.0.1` and
  publish via `tailscale serve --bg --https=443 http://localhost:8787`.
- The iOS app's Settings screen needs the **full URL with port**, e.g.
  `http://my-mac.your-tailnet.ts.net:8787`, plus the bearer token from
  `.env`.

## Troubleshooting

| Symptom                                | Likely cause / fix                                                                  |
|----------------------------------------|-------------------------------------------------------------------------------------|
| `401 invalid_token` from the app       | App's bearer token doesn't match `THELIST_AGENT_TOKEN` in `.env`. Re-paste it.      |
| Tasks stuck in `queued`                | Dispatcher isn't running. Check `thelist-agent.err.log`. Re-run `install.sh`.       |
| Reminder handler error "iMessage not configured" | Set `THELIST_AGENT_IMESSAGE_TO` in `.env` and reload the LaunchAgent.    |
| `runCli` errors with "CLI not configured" | Set `THELIST_AGENT_CLI_BIN` in `.env` (e.g. `copilot` or `claude`). Reload.      |
| Phone can't reach the Mac              | Confirm both devices show in `tailscale status`; try the IP directly.               |

## APNs push notifications

Add the following to `.env` after running `npm run init-token`:

```
APNS_KEY_PATH=/Users/you/Documents/Apple Developer/AuthKey_XXXXXXXXXX.p8
APNS_KEY_ID=XXXXXXXXXX
APNS_TEAM_ID=XXXXXXXXXX
APNS_BUNDLE_ID=com.quincy.The-List
APNS_ENV=development       # use "production" for App Store / TestFlight builds
```

The dispatcher will automatically push to all registered device tokens when
a task transitions to `done` or `failed`. Device tokens are registered by
the iOS app (see `POST /devices` above) and stored in the `devices` SQLite
table.

**In Xcode** (one-time step): Select **The List** target → **Signing &
Capabilities** → **+ Capability** → **Push Notifications**. This wires the
`aps-environment = development` entitlement (already in `.entitlements`)
to your provisioning profile.

## Wake-on-LAN

See `mac-wol-relay/README.md` for full setup. In short:

1. On your **primary Mac** (the one to wake): System Settings → Battery →
   Options → enable **Wake for network access**.
2. Find its MAC address: `networksetup -listallhardwareports`.
3. On your **relay Mac** (always-on, on the same LAN + Tailscale):
   ```bash
   cd mac-wol-relay
   npm install && npm run init-token
   # edit .env (WOL_RELAY_PORT, WOL_RELAY_BROADCASTS to your subnet broadcast)
   ./launchd/install.sh
   ```
4. In The List iOS app Settings → Wake-on-LAN section, enter:
   - Relay URL: `http://<relay-mac-tailscale-name>:8788`
   - Relay Token: from `mac-wol-relay/.env`
   - Target MAC: primary Mac's MAC address

When the primary Mac is unreachable, the iOS app will fire a WoL wake, wait
8 seconds, and retry the task submission automatically.

## Roadmap

- [x] HTTP service skeleton with auth + SQLite queue
- [x] Dispatcher: poll queued tasks, route by category
- [x] Copilot CLI integration
- [x] iMessage integration
- [x] Cross-category reasoning handler
- [x] LaunchAgent install script
- [x] APNs push notifications
- [x] Wake-on-LAN via relay Mac
