import { randomBytes } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";

const envPath = resolve(process.cwd(), ".env");
const token = randomBytes(32).toString("base64url");

let contents = "";
if (existsSync(envPath)) {
  contents = readFileSync(envPath, "utf8");
}

if (/^THELIST_AGENT_TOKEN=.+$/m.test(contents)) {
  console.error(
    "Refusing to overwrite existing THELIST_AGENT_TOKEN in .env. Edit manually if you want to rotate."
  );
  process.exit(1);
}

if (/^THELIST_AGENT_TOKEN=\s*$/m.test(contents)) {
  contents = contents.replace(/^THELIST_AGENT_TOKEN=\s*$/m, `THELIST_AGENT_TOKEN=${token}`);
} else {
  if (contents && !contents.endsWith("\n")) contents += "\n";
  contents += `THELIST_AGENT_TOKEN=${token}\n`;
}

writeFileSync(envPath, contents, { mode: 0o600 });
console.log("Wrote new bearer token to .env. Paste this into the iOS app Settings:");
console.log("");
console.log(token);
console.log("");
