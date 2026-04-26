import { existsSync, readFileSync } from "node:fs";
import { resolve } from "node:path";

function loadDotEnv(path: string): void {
  if (!existsSync(path)) return;
  const text = readFileSync(path, "utf8");
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) continue;
    const eq = line.indexOf("=");
    if (eq === -1) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    if (process.env[key] === undefined) {
      process.env[key] = value;
    }
  }
}

loadDotEnv(resolve(process.cwd(), ".env"));

function required(name: string): string {
  const v = process.env[name];
  if (!v) {
    throw new Error(
      `Missing required environment variable: ${name}. See .env.example.`
    );
  }
  return v;
}

export const config = {
  token: required("THELIST_AGENT_TOKEN"),
  port: Number(process.env.THELIST_AGENT_PORT ?? 8787),
  host: process.env.THELIST_AGENT_HOST ?? "0.0.0.0",
  dataDir: resolve(process.env.THELIST_AGENT_DATA_DIR ?? "./data"),
  imessageTo: process.env.THELIST_AGENT_IMESSAGE_TO ?? "",
  cliBin: process.env.THELIST_AGENT_CLI_BIN ?? "",
  apnsKeyPath:  process.env.APNS_KEY_PATH  ?? "",
  apnsKeyId:    process.env.APNS_KEY_ID    ?? "",
  apnsTeamId:   process.env.APNS_TEAM_ID   ?? "",
  apnsBundleId: process.env.APNS_BUNDLE_ID ?? "",
  apnsEnv:      (process.env.APNS_ENV ?? "development") as "development" | "production",
} as const;
