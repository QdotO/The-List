import { mkdirSync } from "node:fs";
import { join } from "node:path";
import Database from "better-sqlite3";
import { config } from "./config.js";

mkdirSync(config.dataDir, { recursive: true });

export const db = new Database(join(config.dataDir, "queue.sqlite"));
db.pragma("journal_mode = WAL");
db.pragma("foreign_keys = ON");

db.exec(`
  CREATE TABLE IF NOT EXISTS tasks (
    id              TEXT PRIMARY KEY,
    client_id       TEXT,
    title           TEXT NOT NULL,
    notes           TEXT NOT NULL DEFAULT '',
    category        TEXT NOT NULL,
    priority        INTEGER NOT NULL DEFAULT 1,
    expiration_date TEXT,
    app_status      TEXT NOT NULL DEFAULT 'unknown',
    app_updated_at  TEXT,
    status          TEXT NOT NULL DEFAULT 'queued',
    result          TEXT,
    error           TEXT,
    submitted_at    TEXT NOT NULL,
    updated_at      TEXT NOT NULL,
    started_at      TEXT,
    finished_at     TEXT
  );
  CREATE INDEX IF NOT EXISTS idx_tasks_status     ON tasks(status);
  CREATE INDEX IF NOT EXISTS idx_tasks_updated_at ON tasks(updated_at);
  CREATE INDEX IF NOT EXISTS idx_tasks_client_id  ON tasks(client_id);

  CREATE TABLE IF NOT EXISTS devices (
    id            TEXT PRIMARY KEY,
    device_token  TEXT NOT NULL UNIQUE,
    user_id       TEXT,
    registered_at TEXT NOT NULL,
    updated_at    TEXT NOT NULL
  );
`);

const taskColumns = new Set(
  db.prepare<[], { name: string }>(`PRAGMA table_info(tasks)`).all().map((row) => row.name)
);
if (!taskColumns.has("app_status")) {
  db.exec(`ALTER TABLE tasks ADD COLUMN app_status TEXT NOT NULL DEFAULT 'unknown'`);
}
if (!taskColumns.has("app_updated_at")) {
  db.exec(`ALTER TABLE tasks ADD COLUMN app_updated_at TEXT`);
}
db.exec(`CREATE INDEX IF NOT EXISTS idx_tasks_app_status ON tasks(app_status)`);

export type TaskStatus = "queued" | "running" | "done" | "failed" | "cancelled";

export interface TaskRow {
  id: string;
  client_id: string | null;
  title: string;
  notes: string;
  category: string;
  priority: number;
  expiration_date: string | null;
  app_status: "active" | "completed" | "deleted" | "unknown";
  app_updated_at: string | null;
  status: TaskStatus;
  result: string | null;
  error: string | null;
  submitted_at: string;
  updated_at: string;
  started_at: string | null;
  finished_at: string | null;
}

export interface DeviceRow {
  id: string;
  device_token: string;
  user_id: string | null;
  registered_at: string;
  updated_at: string;
}
