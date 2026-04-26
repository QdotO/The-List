import type Database from "better-sqlite3";
import type { TaskRow } from "../db.js";

export interface GatherOptions {
  categories?: string[];
  withinDays?: number;
  includeStatuses?: string[];
  limit?: number;
  excludeId?: string;
}

export function gatherRelated(
  db: Database.Database,
  task: TaskRow,
  opts: GatherOptions = {}
): TaskRow[] {
  const categories = opts.categories ?? [task.category];
  const withinDays = opts.withinDays ?? 7;
  const statuses = opts.includeStatuses ?? ["queued", "running", "done"];
  const limit = opts.limit ?? 50;
  const excludeId = opts.excludeId ?? task.id;

  const since = new Date(Date.now() - withinDays * 24 * 60 * 60 * 1000).toISOString();

  const catPlaceholders = categories.map(() => "?").join(",");
  const statusPlaceholders = statuses.map(() => "?").join(",");

  const sql =
    `SELECT * FROM tasks
       WHERE category IN (${catPlaceholders})
         AND status IN (${statusPlaceholders})
         AND submitted_at >= ?
         AND id != ?
       ORDER BY submitted_at DESC
       LIMIT ?`;

  const stmt = db.prepare<unknown[], TaskRow>(sql);
  return stmt.all(...categories, ...statuses, since, excludeId, limit);
}
