import { spawn } from "node:child_process";
import { mkdirSync } from "node:fs";
import { join } from "node:path";
import { config } from "../config.js";

export interface RunCliOptions {
  cwd?: string;
  timeoutMs?: number;
  taskId?: string;
}

const DEFAULT_TIMEOUT_MS = 5 * 60 * 1000;

export async function runCli(
  prompt: string,
  opts: RunCliOptions = {}
): Promise<string> {
  if (!config.cliBin) {
    throw new Error(
      "CLI not configured (set THELIST_AGENT_CLI_BIN in .env to enable LLM calls)"
    );
  }

  let cwd = opts.cwd;
  if (!cwd) {
    const runId = opts.taskId ?? `run-${Date.now()}`;
    cwd = join(config.dataDir, "runs", runId);
  }
  mkdirSync(cwd, { recursive: true });

  const timeoutMs = opts.timeoutMs ?? DEFAULT_TIMEOUT_MS;

  return await new Promise<string>((resolve, reject) => {
    const child = spawn(config.cliBin, [], {
      cwd,
      stdio: ["pipe", "pipe", "pipe"],
    });

    let stdout = "";
    let stderr = "";
    let killedByTimeout = false;

    const timer = setTimeout(() => {
      killedByTimeout = true;
      child.kill("SIGKILL");
    }, timeoutMs);

    child.stdout.on("data", (chunk: Buffer) => {
      stdout += chunk.toString("utf8");
    });
    child.stderr.on("data", (chunk: Buffer) => {
      stderr += chunk.toString("utf8");
    });

    child.on("error", (err) => {
      clearTimeout(timer);
      reject(err);
    });

    child.on("close", (code) => {
      clearTimeout(timer);
      if (killedByTimeout) {
        reject(new Error(`CLI timed out after ${timeoutMs}ms`));
        return;
      }
      if (code !== 0) {
        const errSnippet = stderr.trim().slice(0, 2000);
        reject(
          new Error(
            `CLI exited with code ${code}${errSnippet ? `: ${errSnippet}` : ""}`
          )
        );
        return;
      }
      resolve(stdout);
    });

    child.stdin.end(prompt, "utf8");
  });
}
