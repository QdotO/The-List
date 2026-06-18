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
  token: required("WOL_RELAY_TOKEN"),
  port: Number(process.env.WOL_RELAY_PORT ?? 8788),
  host: process.env.WOL_RELAY_HOST ?? "0.0.0.0",
  broadcasts: (process.env.WOL_RELAY_BROADCASTS ?? "255.255.255.255")
    .split(/\s+/)
    .filter(Boolean),
  portUdp: Number(process.env.WOL_RELAY_PORT_UDP ?? 9),
} as const;
