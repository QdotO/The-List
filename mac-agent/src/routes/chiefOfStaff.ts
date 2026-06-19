import { Router } from "express";
import { db, type TaskRow } from "../db.js";

export const chiefOfStaffRouter = Router();

type StatusCount = {
  status: string;
  count: number;
};

const ACTIONABLE_CATEGORIES = new Set([
  "Shopping",
  "Grocery",
  "Household",
  "Reminder",
  "To-Do",
]);

const statusCountsStmt = db.prepare<[], StatusCount>(
  `SELECT status, COUNT(*) AS count FROM tasks GROUP BY status`
);

const totalStmt = db.prepare<[], { count: number }>(
  `SELECT COUNT(*) AS count FROM tasks`
);

const appStatusCountsStmt = db.prepare<[], StatusCount>(
  `SELECT app_status AS status, COUNT(*) AS count
     FROM tasks
    WHERE app_status != 'unknown'
    GROUP BY app_status`
);

const appActiveStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE app_status = 'active'
   ORDER BY
     priority DESC,
     updated_at DESC
   LIMIT ?
`);

const appActiveIncludingDoneStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE app_status = 'active' OR status = 'done'
   ORDER BY
     CASE
       WHEN app_status = 'active' THEN 0
       WHEN status = 'done' THEN 1
       ELSE 2
     END,
     priority DESC,
     updated_at DESC
   LIMIT ?
`);

const openStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE status IN ('queued', 'running')
   ORDER BY
     CASE status
       WHEN 'running' THEN 0
       WHEN 'queued' THEN 1
       ELSE 3
     END,
     priority DESC,
     updated_at DESC
   LIMIT ?
`);

const openIncludingDoneStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE status IN ('queued', 'running', 'done')
   ORDER BY
     CASE status
       WHEN 'running' THEN 0
       WHEN 'queued' THEN 1
       WHEN 'done' THEN 2
       ELSE 4
     END,
     priority DESC,
     updated_at DESC
   LIMIT ?
`);

const recentCompletedStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE status = 'done'
   ORDER BY updated_at DESC
   LIMIT ?
`);

const recentFailedStmt = db.prepare<[number], TaskRow>(`
  SELECT * FROM tasks
   WHERE status = 'failed'
   ORDER BY updated_at DESC
   LIMIT ?
`);

function parseLimit(value: unknown): number {
  const raw = Array.isArray(value) ? value[0] : value;
  const parsed = typeof raw === "string" ? Number(raw) : NaN;
  if (!Number.isFinite(parsed)) return 25;
  return Math.max(1, Math.min(500, Math.trunc(parsed)));
}

function parseBoolean(value: unknown): boolean {
  const raw = Array.isArray(value) ? value[0] : value;
  return raw === "true" || raw === "1" || raw === "yes";
}

function suggestedChiefAction(task: TaskRow): string {
  if (task.status === "failed") {
    return "Inspect failure, summarize blocker, then retry only after user confirms next action.";
  }

  switch (task.category) {
    case "Shopping":
    case "Grocery":
      return "Use browser to build a cart from task details, then stop before checkout or purchase.";
    case "Household":
      return "Use browser to research or queue household supply options, then stop before payment or order submission.";
    case "Reminder":
      return "Prepare reminder or message text, then ask before sending or scheduling.";
    case "To-Do":
      return "Take first concrete browser or Codex-thread step that moves task forward; stop before irreversible changes.";
    case "Note":
      return "Use as context for planning; no browser action unless note explicitly asks for one.";
    default:
      return "Review task details and propose next concrete step before acting.";
  }
}

function isActionCandidate(task: TaskRow): boolean {
  if (!ACTIONABLE_CATEGORIES.has(task.category)) return false;
  if (task.app_status === "completed" || task.app_status === "deleted") return false;
  if (task.status !== "queued" && task.status !== "running") return false;
  return true;
}

function rowToChiefTask(task: TaskRow) {
  return {
    id: task.id,
    clientId: task.client_id,
    title: task.title,
    notes: task.notes,
    category: task.category,
    priority: task.priority,
    expirationDate: task.expiration_date,
    status: task.status,
    result: task.result,
    error: task.error,
    submittedAt: task.submitted_at,
    updatedAt: task.updated_at,
    startedAt: task.started_at,
    finishedAt: task.finished_at,
    isActionCandidate: isActionCandidate(task),
    suggestedChiefAction: suggestedChiefAction(task),
  };
}

export function buildChiefBrief(options: { limit?: number; includeDone?: boolean } = {}) {
  const limit = options.limit ?? 25;
  const includeDone = options.includeDone ?? false;
  const appRows = includeDone
    ? appActiveIncludingDoneStmt.all(limit)
    : appActiveStmt.all(limit);
  const queueRows = includeDone
    ? openIncludingDoneStmt.all(limit)
    : openStmt.all(limit);
  const recentCompletedRows = recentCompletedStmt.all(Math.min(limit, 25));
  const recentFailedRows = recentFailedStmt.all(Math.min(limit, 25));
  const statusCounts = statusCountsStmt.all();
  const byStatus = Object.fromEntries(
    statusCounts.map((row) => [row.status, row.count])
  );
  const appStatusCounts = appStatusCountsStmt.all();
  const byAppStatus = Object.fromEntries(
    appStatusCounts.map((row) => [row.status, row.count])
  );
  const hasAppMirror = appStatusCounts.length > 0;
  const openRows = hasAppMirror ? appRows : queueRows;
  const queueActive = (byStatus.queued ?? 0) + (byStatus.running ?? 0);
  const appActive = byAppStatus.active ?? 0;
  const openCount = hasAppMirror ? appActive : queueActive;
  const actionCandidates = openRows.filter(isActionCandidate);

  return {
    generatedAt: new Date().toISOString(),
    summary: {
      totalTracked: totalStmt.get()?.count ?? 0,
      open: openCount,
      openSource: hasAppMirror ? "appMirror" : "queue",
      appActive,
      queueActive,
      historicalFailed: byStatus.failed ?? 0,
      completed: byStatus.done ?? 0,
      actionCandidates: actionCandidates.length,
      byStatus,
      byAppStatus,
    },
    openTasks: openRows.map(rowToChiefTask),
    actionCandidates: actionCandidates.map(rowToChiefTask),
    recentCompleted: recentCompletedRows.map(rowToChiefTask),
    recentFailed: recentFailedRows.map(rowToChiefTask),
    safetyRules: [
      "Never submit purchases, payments, forms, messages, or destructive account changes without explicit user confirmation.",
      "Use browser actions only for concrete next steps linked to a listed task.",
      "Report exact tab/site state and stop when credentials, payment, or final submission is reached.",
    ],
    chiefPrompt:
      "Use actionCandidates to pick browser-helpable next steps. Start read-only, make reversible progress, and stop for confirmation before final submissions or charges.",
  };
}

chiefOfStaffRouter.get("/brief", (req, res) => {
  const limit = parseLimit(req.query.limit);
  const includeDone = parseBoolean(req.query.includeDone);
  res.json(buildChiefBrief({ limit, includeDone }));
});
