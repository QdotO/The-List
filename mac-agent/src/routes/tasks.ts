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
});

const patchSchema = z.object({
  status: z.enum(STATUSES as [TaskStatus, ...TaskStatus[]]).optional(),
  result: z.string().max(200_000).optional(),
  error: z.string().max(10_000).optional(),
});

function rowToDto(r: TaskRow) {
  return {
    id: r.id,
    clientId: r.client_id,
    title: r.title,
    notes: r.notes,
    category: r.category,
    priority: r.priority,
    expirationDate: r.expiration_date,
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
                     expiration_date, status, submitted_at, updated_at)
  VALUES (@id, @client_id, @title, @notes, @category, @priority,
          @expiration_date, 'queued', @now, @now)
`);

const getStmt = db.prepare<[string], TaskRow>(`SELECT * FROM tasks WHERE id = ?`);

const sinceStmt = db.prepare<[string], TaskRow>(
  `SELECT * FROM tasks WHERE updated_at > ? ORDER BY updated_at ASC LIMIT 500`
);

const listAllStmt = db.prepare<[], TaskRow>(
  `SELECT * FROM tasks ORDER BY updated_at DESC LIMIT 200`
);

tasksRouter.post("/", (req, res) => {
  const parsed = createSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_body", issues: parsed.error.issues });
    return;
  }
  const now = new Date().toISOString();
  const id = randomUUID();
  insertStmt.run({
    id,
    client_id: parsed.data.clientId ?? null,
    title: parsed.data.title,
    notes: parsed.data.notes,
    category: parsed.data.category,
    priority: parsed.data.priority,
    expiration_date: parsed.data.expirationDate ?? null,
    now,
  });
  const row = getStmt.get(id);
  res.status(201).json(rowToDto(row!));
});

tasksRouter.get("/", (req, res) => {
  const since = typeof req.query.since === "string" ? req.query.since : null;
  const rows = since ? sinceStmt.all(since) : listAllStmt.all();
  res.json({ tasks: rows.map(rowToDto) });
});

tasksRouter.get("/:id", (req, res) => {
  const row = getStmt.get(req.params.id);
  if (!row) {
    res.status(404).json({ error: "not_found" });
    return;
  }
  res.json(rowToDto(row));
});

tasksRouter.patch("/:id", (req, res) => {
  const parsed = patchSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_body", issues: parsed.error.issues });
    return;
  }
  const existing = getStmt.get(req.params.id);
  if (!existing) {
    res.status(404).json({ error: "not_found" });
    return;
  }
  const now = new Date().toISOString();
  const next: TaskStatus = parsed.data.status ?? existing.status;

  const startedAt =
    next === "running" && !existing.started_at ? now : existing.started_at;
  const finishedAt =
    next === "done" || next === "failed" || next === "cancelled" ? now : existing.finished_at;

  db.prepare(
    `UPDATE tasks
       SET status = ?, result = COALESCE(?, result), error = COALESCE(?, error),
           started_at = ?, finished_at = ?, updated_at = ?
     WHERE id = ?`
  ).run(
    next,
    parsed.data.result ?? null,
    parsed.data.error ?? null,
    startedAt,
    finishedAt,
    now,
    req.params.id
  );

  res.json(rowToDto(getStmt.get(req.params.id)!));
});
