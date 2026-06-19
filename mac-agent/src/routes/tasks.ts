import { Router } from "express";
import { randomUUID } from "node:crypto";
import { z } from "zod";
import { db, type TaskRow, type TaskStatus } from "../db.js";

export const tasksRouter = Router();

const CATEGORIES = [
  "Shopping",
  "To-Do",
  "Note",
  "Reminder",
  "Household",
  "Grocery",
] as const;

const STATUSES: readonly TaskStatus[] = [
  "queued",
  "running",
  "done",
  "failed",
  "cancelled",
];

const createSchema = z.object({
  clientId: z.string().min(1).max(128).optional(),
  title: z.string().min(1).max(500),
  notes: z.string().max(10_000).default(""),
  category: z.enum(CATEGORIES),
  priority: z.number().int().min(0).max(2).default(1),
  expirationDate: z.string().datetime().optional(),
  appStatus: z.enum(["active", "completed", "deleted"]).default("active"),
});

type TaskCreateInput = z.infer<typeof createSchema>;

const patchSchema = z.object({
  status: z.enum(STATUSES as [TaskStatus, ...TaskStatus[]]).optional(),
  appStatus: z.enum(["active", "completed", "deleted"]).optional(),
  result: z.string().max(200_000).optional(),
  error: z.string().max(10_000).optional(),
});

type TaskPatchInput = z.infer<typeof patchSchema>;

type TaskListOptions = {
  since?: string | null;
  sinceId?: string | null;
  afterId?: string | null;
  limit?: number | null;
};

export function rowToDto(r: TaskRow) {
  return {
    id: r.id,
    clientId: r.client_id,
    title: r.title,
    notes: r.notes,
    category: r.category,
    priority: r.priority,
    expirationDate: r.expiration_date,
    appStatus: r.app_status,
    appUpdatedAt: r.app_updated_at,
    status: r.status,
    result: r.result,
    error: r.error,
    submittedAt: r.submitted_at,
    updatedAt: r.updated_at,
    startedAt: r.started_at,
    finishedAt: r.finished_at,
  };
}

const insertStmt = db.prepare(`
  INSERT INTO tasks (id, client_id, title, notes, category, priority,
                     expiration_date, app_status, app_updated_at, status,
                     submitted_at, updated_at, finished_at)
  VALUES (@id, @client_id, @title, @notes, @category, @priority,
          @expiration_date, @app_status, @now, @status, @now, @now, @finished_at)
`);

const getStmt = db.prepare<[string], TaskRow>(`SELECT * FROM tasks WHERE id = ?`);

const getExistingByClientIdStmt = db.prepare<[string], TaskRow>(`
  SELECT * FROM tasks
   WHERE client_id = ? AND status IN ('queued', 'running', 'failed')
   ORDER BY
     CASE status
       WHEN 'queued' THEN 0
       WHEN 'running' THEN 1
       WHEN 'failed' THEN 2
       WHEN 'done' THEN 3
       ELSE 4
     END,
     updated_at DESC
   LIMIT 1
`);

const updateQueuedClientTaskStmt = db.prepare(`
  UPDATE tasks
     SET title = @title,
         notes = @notes,
         category = @category,
         priority = @priority,
         expiration_date = @expiration_date,
         app_status = @app_status,
         app_updated_at = @now,
         updated_at = @now
   WHERE id = @id AND status = 'queued'
`);

const sinceStmt = db.prepare<[string, string, string, number], TaskRow>(
  `SELECT * FROM tasks
    WHERE updated_at > ?
       OR (updated_at = ? AND id > ?)
    ORDER BY updated_at ASC, id ASC
    LIMIT ?`
);

const listAllStmt = db.prepare<[number], TaskRow>(
  `SELECT * FROM tasks ORDER BY updated_at ASC, id ASC LIMIT ?`
);

function parseLimit(value: unknown, defaultValue = 500): number {
  const raw = Array.isArray(value) ? value[0] : value;
  const parsed = typeof raw === "string" || typeof raw === "number" ? Number(raw) : NaN;
  if (!Number.isFinite(parsed)) return defaultValue;
  return Math.max(1, Math.min(500, Math.trunc(parsed)));
}

function pageDto(rows: TaskRow[], limit: number) {
  const last = rows.at(-1);
  return {
    tasks: rows.map(rowToDto),
    nextSince: last?.updated_at ?? null,
    nextAfterId: last?.id ?? null,
    hasMore: rows.length === limit,
  };
}

export function listTaskPageFromInput(options: TaskListOptions = {}) {
  const since = options.since ?? null;
  const cursorId = options.sinceId ?? options.afterId ?? "";
  const limit = parseLimit(options.limit);
  const rows = since ? sinceStmt.all(since, since, cursorId, limit) : listAllStmt.all(limit);
  return pageDto(rows, limit);
}

export function listTasksFromInput(options: TaskListOptions = {}) {
  return listTaskPageFromInput(options).tasks;
}

export function createTaskFromInput(data: TaskCreateInput) {
  const now = new Date().toISOString();
  const clientId = data.clientId ?? null;
  const appStatus = data.appStatus ?? "active";
  const initialStatus: TaskStatus = appStatus === "active" ? "queued" : "cancelled";
  const finishedAt = initialStatus === "cancelled" ? now : null;

  if (clientId) {
    const existing = getExistingByClientIdStmt.get(clientId);
    if (existing) {
      if (existing.status === "queued") {
        updateQueuedClientTaskStmt.run({
          id: existing.id,
          title: data.title,
          notes: data.notes,
          category: data.category,
          priority: data.priority,
          expiration_date: data.expirationDate ?? null,
          app_status: appStatus,
          now,
        });
      } else if (existing.app_status !== appStatus) {
        updateAppStatusStmt.run(appStatus, now, now, existing.id);
      }
      if (
        appStatus !== "active" &&
        (existing.status === "queued" || existing.status === "running")
      ) {
        cancelQueuedTaskStmt.run(now, now, existing.id);
      }
      return { statusCode: 200, task: rowToDto(getStmt.get(existing.id)!) };
    }
  }

  const id = randomUUID();
  insertStmt.run({
    id,
    client_id: clientId,
    title: data.title,
    notes: data.notes,
    category: data.category,
    priority: data.priority,
    expiration_date: data.expirationDate ?? null,
    app_status: appStatus,
    status: initialStatus,
    finished_at: finishedAt,
    now,
  });
  const row = getStmt.get(id);
  return { statusCode: 201, task: rowToDto(row!) };
}

tasksRouter.post("/", (req, res) => {
  const parsed = createSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_body", issues: parsed.error.issues });
    return;
  }
  const result = createTaskFromInput(parsed.data);
  res.status(result.statusCode).json(result.task);
});

tasksRouter.get("/", (req, res) => {
  const since = typeof req.query.since === "string" ? req.query.since : null;
  const sinceId = typeof req.query.sinceId === "string" ? req.query.sinceId : null;
  const afterId = typeof req.query.afterId === "string" ? req.query.afterId : null;
  res.json(
    listTaskPageFromInput({ since, sinceId, afterId, limit: parseLimit(req.query.limit) })
  );
});

tasksRouter.get("/:id", (req, res) => {
  const row = getStmt.get(req.params.id);
  if (!row) {
    res.status(404).json({ error: "not_found" });
    return;
  }
  res.json(rowToDto(row));
});

const updateAppStatusStmt = db.prepare<[string, string, string, string]>(
  `UPDATE tasks
      SET app_status = ?, app_updated_at = ?, updated_at = ?
    WHERE id = ?`
);

const cancelQueuedTaskStmt = db.prepare<[string, string, string]>(
  `UPDATE tasks
      SET status = 'cancelled', finished_at = ?, updated_at = ?
    WHERE id = ? AND status IN ('queued', 'running')`
);

export function patchTaskFromInput(id: string, data: TaskPatchInput) {
  const existing = getStmt.get(id);
  if (!existing) return null;

  const now = new Date().toISOString();
  let next: TaskStatus = data.status ?? existing.status;
  if (
    data.appStatus !== undefined &&
    data.appStatus !== "active" &&
    (existing.status === "queued" || existing.status === "running")
  ) {
    next = "cancelled";
  }

  const startedAt =
    next === "running" && !existing.started_at ? now : existing.started_at;
  const finishedAt =
    next === "done" || next === "failed" || next === "cancelled" ? now : existing.finished_at;
  const appStatus = data.appStatus ?? existing.app_status;
  const appUpdatedAt =
    data.appStatus && data.appStatus !== existing.app_status ? now : existing.app_updated_at;

  db.prepare(
    `UPDATE tasks
       SET status = ?, result = COALESCE(?, result), error = COALESCE(?, error),
           app_status = ?, app_updated_at = ?,
           started_at = ?, finished_at = ?, updated_at = ?
     WHERE id = ?`
  ).run(
    next,
    data.result ?? null,
    data.error ?? null,
    appStatus,
    appUpdatedAt,
    startedAt,
    finishedAt,
    now,
    id
  );

  return rowToDto(getStmt.get(id)!);
}

tasksRouter.patch("/:id", (req, res) => {
  const parsed = patchSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_body", issues: parsed.error.issues });
    return;
  }
  const updated = patchTaskFromInput(req.params.id, parsed.data);
  if (!updated) {
    res.status(404).json({ error: "not_found" });
    return;
  }
  res.json(updated);
});
