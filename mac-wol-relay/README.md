# mac-wol-relay

A lightweight Wake-on-LAN relay service that runs on an always-on Mac and exposes an HTTP endpoint reachable over Tailscale. When the iOS app (or any client) sends a `POST /wake` request, the relay broadcasts a WoL magic packet on the LAN to wake the sleeping primary Mac.

## Topology

```
iOS app / primary Mac service
         │  HTTP POST /wake  (Tailscale)
         ▼
  Relay Mac  ──────────────────────────────────┐
  (always on, LAN + Tailscale)                 │  UDP broadcast (LAN)
         │                                     ▼
         └─────────────────────────►  Primary Mac (sleeping)
                                    wakes on magic packet
```

## Prerequisites on the primary Mac

1. Open **System Settings → Energy Saver** (or **Battery → Options** on Apple Silicon).
2. Enable **"Wake for network access"**.
3. If the primary Mac is connected via Ethernet, that adapter supports WoL natively. Wi-Fi support varies by hardware.

## Find the primary Mac's MAC address

Run this on the primary Mac:

```bash
networksetup -listallhardwareports
```

Look for **Ethernet** (or Wi-Fi) and copy the **Ethernet Address** field, e.g. `a8:66:7f:1b:2c:3d`.

## Quick start

```bash
# 1. Install dependencies
cd mac-wol-relay
npm install

# 2. Generate a bearer token and write it to .env
npm run init-token

# 3. Configure the relay
cp .env.example .env   # if .env doesn't exist yet
# Edit .env:
#   WOL_RELAY_PORT=8788
#   WOL_RELAY_BROADCASTS=192.168.1.255   # your LAN subnet broadcast
#   WOL_RELAY_PORT_UDP=9

# 4. Install as a persistent LaunchAgent (auto-starts at login)
./launchd/install.sh
```

### Development mode

```bash
npm run dev
```

### Manual build & run

```bash
npm run build
npm start
```

## API reference

### `GET /healthz`

No authentication required.

**Response 200**
```json
{ "ok": true, "service": "wol-relay" }
```

---

### `POST /wake`

**Headers**
```
Authorization: Bearer <WOL_RELAY_TOKEN>
Content-Type: application/json
```

**Body**
```jsonc
{
  "mac": "A8:66:7F:1B:2C:3D",       // required — MAC address of the target machine
  "broadcasts": ["192.168.1.255"],   // optional — overrides WOL_RELAY_BROADCASTS
  "port": 9                          // optional — overrides WOL_RELAY_PORT_UDP
}
```

The `mac` field accepts colon-separated (`AA:BB:CC:DD:EE:FF`), hyphen-separated (`AA-BB-CC-DD-EE-FF`), or plain hex (`AABBCCDDEEFF`) formats.

**Response 200**
```json
{
  "ok": true,
  "mac": "A8:66:7F:1B:2C:3D",
  "sentTo": ["192.168.1.255"]
}
```

**Response 400** — invalid or missing MAC address
```json
{ "error": "invalid_mac" }
```

**Response 401** — missing or wrong bearer token
```json
{ "error": "missing_bearer_token" }
```
or
```json
{ "error": "invalid_token" }
```

---

## Integration with the iOS app

In **The List** app, open **Settings** and enter:

| Field | Value |
|-------|-------|
| WoL Relay URL | `http://<relay-tailscale-ip>:8788/wake` |
| WoL Relay Token | value from `npm run init-token` |
| Primary Mac MAC address | e.g. `A8:66:7F:1B:2C:3D` |

The app sends `POST /wake` with the configured MAC address when it needs the primary Mac to be awake before dispatching a task.

## Environment variables

| Variable | Default | Description |
|----------|---------|-------------|
| `WOL_RELAY_TOKEN` | *(required)* | Bearer token for authentication |
| `WOL_RELAY_PORT` | `8788` | HTTP port the relay listens on |
| `WOL_RELAY_HOST` | `0.0.0.0` | HTTP bind address |
| `WOL_RELAY_BROADCASTS` | `255.255.255.255` | Space-separated LAN broadcast addresses |
| `WOL_RELAY_PORT_UDP` | `9` | UDP port for WoL packets (try `7` if `9` doesn't work) |

## Uninstall

```bash
./launchd/uninstall.sh
```
