import { connect as h2Connect } from "node:http2";
import type { ClientHttp2Session } from "node:http2";
import { sign } from "node:crypto";
import { readFileSync } from "node:fs";
import { config } from "../config.js";

export interface ApnsPayload {
  aps: {
    alert?: { title?: string; body?: string };
    badge?: number;
    sound?: string;
    "content-available"?: 1;
  };
  taskId?: string;
}

// ── JWT ──────────────────────────────────────────────────────────────────────

function base64url(buf: Buffer): string {
  return buf.toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
}

let cachedJwt: string | null = null;
let jwtGeneratedAt = 0;
const JWT_TTL_MS = 55 * 60 * 1000;

function generateJwt(): string {
  const header = base64url(
    Buffer.from(JSON.stringify({ alg: "ES256", kid: config.apnsKeyId }))
  );
  const jwtPayload = base64url(
    Buffer.from(JSON.stringify({ iss: config.apnsTeamId, iat: Math.floor(Date.now() / 1000) }))
  );
  const signingInput = `${header}.${jwtPayload}`;
  const privateKey = readFileSync(config.apnsKeyPath, "utf8");
  const sig = sign("sha256", Buffer.from(signingInput), {
    key: privateKey,
    dsaEncoding: "ieee-p1363",
  });
  return `${signingInput}.${base64url(sig)}`;
}

function getJwt(): string {
  const now = Date.now();
  if (!cachedJwt || now - jwtGeneratedAt > JWT_TTL_MS) {
    cachedJwt = generateJwt();
    jwtGeneratedAt = now;
  }
  return cachedJwt;
}

// ── HTTP/2 session ────────────────────────────────────────────────────────────

const APNS_HOST_DEV = "api.sandbox.push.apple.com";
const APNS_HOST_PROD = "api.push.apple.com";

let h2Session: ClientHttp2Session | null = null;

function getApnsAuthority(): string {
  return config.apnsEnv === "production" ? APNS_HOST_PROD : APNS_HOST_DEV;
}

function getSession(): ClientHttp2Session {
  if (h2Session && !h2Session.destroyed && !h2Session.closed) {
    return h2Session;
  }
  const newSession = h2Connect(`https://${getApnsAuthority()}`);
  newSession.on("error", (err: Error) => {
    console.error("[apns] HTTP/2 session error:", err);
    newSession.destroy();
    if (h2Session === newSession) h2Session = null;
  });
  newSession.on("close", () => {
    if (h2Session === newSession) h2Session = null;
  });
  h2Session = newSession;
  return newSession;
}

// ── Public API ────────────────────────────────────────────────────────────────

export function isApnsConfigured(): boolean {
  return !!(config.apnsKeyPath && config.apnsKeyId && config.apnsTeamId && config.apnsBundleId);
}

export async function sendPush(deviceToken: string, payload: ApnsPayload): Promise<void> {
  const jwt = getJwt();
  const sess = getSession();
  const pushType =
    payload.aps["content-available"] === 1 && !payload.aps.alert ? "background" : "alert";
  const body = JSON.stringify(payload);

  return new Promise<void>((resolve, reject) => {
    const req = sess.request({
      ":method": "POST",
      ":path": `/3/device/${deviceToken}`,
      ":authority": getApnsAuthority(),
      authorization: `bearer ${jwt}`,
      "apns-topic": config.apnsBundleId,
      "apns-priority": "10",
      "apns-push-type": pushType,
      "content-type": "application/json",
      "content-length": Buffer.byteLength(body),
    });

    req.on("response", (headers) => {
      const status = headers[":status"] ?? 0;
      let responseBody = "";
      req.on("data", (chunk: unknown) => {
        responseBody += chunk instanceof Buffer ? chunk.toString("utf8") : String(chunk);
      });
      req.on("end", () => {
        if (status === 200) {
          resolve();
        } else {
          let reason = "UnknownError";
          try {
            const parsed = JSON.parse(responseBody) as { reason?: string };
            reason = parsed.reason ?? reason;
          } catch {
            // ignore JSON parse errors
          }
          reject(new Error(`APNs error ${status}: ${reason}`));
        }
      });
    });

    req.on("error", (err: Error) => {
      reject(err);
    });

    req.end(body);
  });
}
