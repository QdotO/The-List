import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { config } from "../config.js";

const execFileP = promisify(execFile);

function escapeForAppleScript(s: string): string {
  return s.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
}

export async function sendIMessage(body: string, to?: string): Promise<void> {
  const target = to ?? config.imessageTo;
  if (!target) {
    throw new Error("iMessage not configured");
  }

  const script =
    `tell application "Messages"\n` +
    `  set targetService to 1st service whose service type = iMessage\n` +
    `  set targetBuddy to buddy "${escapeForAppleScript(target)}" of targetService\n` +
    `  send "${escapeForAppleScript(body)}" to targetBuddy\n` +
    `end tell`;

  await execFileP("osascript", ["-e", script]);
}
