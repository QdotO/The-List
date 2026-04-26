import { db, type TaskRow, type TaskStatus } from "./db.js";
import { getHandler, type HandlerContext } from "./handlers/index.js";
import { runCli } from "./integrations/copilotCli.js";
import { sendIMessage } from "./integrations/imessage.js";
import { gatherRelated } from "./handlers/crossCategory.js";

const POLL_INTERVAL_MS = 1500;

const claimStmt = db.prepare<[], TaskRow>(
  `SELECT * FROM tasks
     WHERE status = 'queued'
     ORDER BY priority DESC, submitted_at ASC
     LIMIT 1`
);

const markRunningStmt = db.prepare(
  `UPDATE tasks
     SET status = 'running', started_at = ?, updated_at = ?
     WHERE id = ? AND status = 'queued'`
);

const markDoneStmt = db.prepare(
  `UPDATE tasks
     SET status = ?, result = ?, error = ?, finished_at = ?, updated_at = ?
     WHERE id = ?`
);

let inFlight = false;
let started = false;

async function processOne(): Promise<void> {
  const task = claimStmt.get();
  if (!task) return;

  const now = new Date().toISOString();
  const claimResult = markRunningStmt.run(now, now, task.id);
  if (claimResult.changes === 0) {
    return;
  }

  const claimed: TaskRow = {
    ...task,
    status: "running",
    started_at: task.started_at ?? now,
    updated_at: now,
  };

  const ctx: HandlerContext = {
    task: claimed,
    db,
    tools: { runCli, sendIMessage, recentTasks: gatherRelated },
  };

  let finalStatus: TaskStatus = "done";
  let result: string | null = null;
  let error: string | null = null;

  try {
    const handler = getHandler(claimed.category);
    const out = await handler(ctx);
    result = out;
  } catch (err) {
    finalStatus = "failed";
    const e = err as Error;
    const msg = e?.message ?? String(err);
    const stack = (e?.stack ?? "").split("\n").slice(0, 5).join("\n");
    error = `${msg}\n${stack}`.slice(0, 10_000);
    console.error(`[dispatcher] task ${claimed.id} failed:`, err);
  }

  const finishedAt = new Date().toISOString();
  markDoneStmt.run(finalStatus, result, error, finishedAt, finishedAt, claimed.id);
}

async function tick(): Promise<void> {
  if (inFlight) return;
  inFlight = true;
  try {
    await processOne();
  } catch (err) {
    console.error("[dispatcher] tick error:", err);
  } finally {
    inFlight = false;
  }
}

export function startDispatcher(): void {
  if (started) return;
  started = true;
  console.log("[dispatcher] starting polling loop");
  setInterval(() => {
    void tick();
  }, POLL_INTERVAL_MS);
}
