import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, beforeEach, test } from "node:test";

process.env.THELIST_AGENT_TOKEN = "test-token";
const dataDir = mkdtempSync(join(tmpdir(), "thelist-agent-test-"));
process.env.THELIST_AGENT_DATA_DIR = dataDir;

const [
  { db },
  { createTaskFromInput, listTaskPageFromInput, listTasksFromInput, patchTaskFromInput },
  { buildChiefBrief },
  { finalizeRunningTask },
] = await Promise.all([
  import("../src/db.js"),
  import("../src/routes/tasks.js"),
  import("../src/routes/chiefOfStaff.js"),
  import("../src/dispatcher.js"),
]);

type CountRow = { count: number };

function taskCount(): number {
  return db.prepare<[], CountRow>("SELECT COUNT(*) AS count FROM tasks").get()!.count;
}

after(() => {
  db.close();
  rmSync(dataDir, { recursive: true, force: true });
});

beforeEach(() => {
  db.prepare("DELETE FROM tasks").run();
});

test("duplicate app submissions return same queued task for clientId", async () => {
  const first = createTaskFromInput({
    clientId: "listitem-1",
    title: "Put the shelf together",
    notes: "",
    category: "Household",
    priority: 1,
  });
  assert.equal(first.statusCode, 201);

  const second = createTaskFromInput({
    clientId: "listitem-1",
    title: "Put the shelf together today",
    notes: "Use garage tools",
    category: "Household",
    priority: 2,
  });
  assert.equal(second.statusCode, 200);

  assert.equal(second.task.id, first.task.id);
  assert.equal(second.task.title, "Put the shelf together today");
  assert.equal(second.task.priority, 2);
  assert.equal(taskCount(), 1);
});

test("duplicate app submissions do not create replacement for failed clientId", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-failed",
    title: "Wash nice shirts",
    notes: "",
    category: "Household",
    priority: 1,
  });
  db.prepare("UPDATE tasks SET status = 'failed', error = ? WHERE id = ?").run(
    "handler failed",
    created.task.id
  );

  const retry = createTaskFromInput({
    clientId: "listitem-failed",
    title: "Wash nice shirts",
    notes: "",
    category: "Household",
    priority: 1,
  });
  assert.equal(retry.statusCode, 200);

  assert.equal(retry.task.id, created.task.id);
  assert.equal(retry.task.status, "failed");
  assert.equal(taskCount(), 1);
});

test("completed app item cancels queued task instead of marking it done", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-complete",
    title: "Order LED light channels",
    notes: "",
    category: "Shopping",
    priority: 1,
    appStatus: "active",
  });

  const updated = patchTaskFromInput(created.task.id, { appStatus: "completed" });

  assert.notEqual(updated, null);
  assert.equal(updated!.status, "cancelled");
  assert.equal(updated!.appStatus, "completed");
});

test("completed-before-submit creates cancelled task that dispatcher will not claim", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-completed-before-submit",
    title: "Already handled",
    notes: "",
    category: "To-Do",
    priority: 1,
    appStatus: "completed",
  });

  assert.equal(created.statusCode, 201);
  assert.equal(created.task.status, "cancelled");
  assert.equal(created.task.appStatus, "completed");
});

test("deleted app create is cancelled and mirrored as deleted", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-deleted-before-submit",
    title: "Remove stale thing",
    notes: "",
    category: "Note",
    priority: 0,
    appStatus: "deleted",
  });

  assert.equal(created.statusCode, 201);
  assert.equal(created.task.status, "cancelled");
  assert.equal(created.task.appStatus, "deleted");
});

test("deleted app status cancels running task and blocks dispatcher overwrite", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-delete-running",
    title: "Stop running task",
    notes: "",
    category: "To-Do",
    priority: 1,
    appStatus: "active",
  });
  patchTaskFromInput(created.task.id, { status: "running" });

  const deleted = patchTaskFromInput(created.task.id, { appStatus: "deleted" });
  const didFinalize = finalizeRunningTask(
    created.task.id,
    "done",
    "completed after app delete",
    null,
    "2026-06-18T12:00:02.000Z"
  );
  const row = db
    .prepare<[string], { status: string; app_status: string; result: string | null }>(
      "SELECT status, app_status, result FROM tasks WHERE id = ?"
    )
    .get(created.task.id)!;

  assert.equal(deleted?.status, "cancelled");
  assert.equal(deleted?.appStatus, "deleted");
  assert.equal(didFinalize, false);
  assert.deepEqual(row, {
    status: "cancelled",
    app_status: "deleted",
    result: null,
  });
});

test("deleted app status wins over explicit queued status", async () => {
  const created = createTaskFromInput({
    clientId: "listitem-explicit-queued-delete",
    title: "Do not run deleted work",
    notes: "",
    category: "To-Do",
    priority: 1,
    appStatus: "active",
  });

  const deleted = patchTaskFromInput(created.task.id, {
    status: "queued",
    appStatus: "deleted",
  });

  assert.equal(deleted?.status, "cancelled");
  assert.equal(deleted?.appStatus, "deleted");
});

test("reopened cancelled or done clientId creates replacement task", async () => {
  const cancelled = createTaskFromInput({
    clientId: "listitem-reopen-cancelled",
    title: "Cancelled task",
    notes: "",
    category: "To-Do",
    priority: 1,
    appStatus: "completed",
  });
  const reopenedCancelled = createTaskFromInput({
    clientId: "listitem-reopen-cancelled",
    title: "Cancelled task reopened",
    notes: "",
    category: "To-Do",
    priority: 1,
    appStatus: "active",
  });

  assert.equal(reopenedCancelled.statusCode, 201);
  assert.notEqual(reopenedCancelled.task.id, cancelled.task.id);
  assert.equal(reopenedCancelled.task.status, "queued");

  const done = createTaskFromInput({
    clientId: "listitem-reopen-done",
    title: "Done task",
    notes: "",
    category: "Household",
    priority: 1,
  });
  patchTaskFromInput(done.task.id, { status: "done", result: "finished" });
  const reopenedDone = createTaskFromInput({
    clientId: "listitem-reopen-done",
    title: "Done task reopened",
    notes: "",
    category: "Household",
    priority: 1,
  });

  assert.equal(reopenedDone.statusCode, 201);
  assert.notEqual(reopenedDone.task.id, done.task.id);
  assert.equal(reopenedDone.task.status, "queued");
});

test("incremental list uses cursor id to include same-timestamp rows after cursor", async () => {
  const ts = "2026-06-18T12:00:00.000Z";
  const insert = db.prepare(`
    INSERT INTO tasks (id, client_id, title, notes, category, priority,
                       expiration_date, app_status, app_updated_at, status,
                       submitted_at, updated_at)
    VALUES (@id, @client_id, @title, '', 'To-Do', 1, NULL, 'active',
            @ts, 'queued', @ts, @ts)
  `);
  for (const id of ["task-a", "task-b", "task-c"]) {
    insert.run({ id, client_id: id, title: id, ts });
  }

  const updates = listTasksFromInput({ since: ts, sinceId: "task-a" });

  assert.deepEqual(updates.map((task: { id: string }) => task.id), ["task-b", "task-c"]);
});

test("first sync page starts oldest and advances with next cursor", async () => {
  const insert = db.prepare(`
    INSERT INTO tasks (id, client_id, title, notes, category, priority,
                       expiration_date, app_status, app_updated_at, status,
                       submitted_at, updated_at)
    VALUES (@id, @client_id, @title, '', 'To-Do', 1, NULL, 'active',
            @ts, 'queued', @ts, @ts)
  `);
  insert.run({
    id: "newer",
    client_id: "newer",
    title: "newer",
    ts: "2026-06-18T12:00:00.000Z",
  });
  insert.run({
    id: "older",
    client_id: "older",
    title: "older",
    ts: "2026-06-18T11:00:00.000Z",
  });

  const first = listTaskPageFromInput({ limit: 1 });
  const second = listTaskPageFromInput({
    since: first.nextSince,
    afterId: first.nextAfterId,
    limit: 1,
  });

  assert.deepEqual(first.tasks.map((task: { id: string }) => task.id), ["older"]);
  assert.equal(first.nextSince, "2026-06-18T11:00:00.000Z");
  assert.equal(first.nextAfterId, "older");
  assert.equal(first.hasMore, true);
  assert.deepEqual(second.tasks.map((task: { id: string }) => task.id), ["newer"]);
});

test("same-timestamp page exposes cursor metadata beyond page limit", async () => {
  const ts = "2026-06-18T12:00:00.000Z";
  const insert = db.prepare(`
    INSERT INTO tasks (id, client_id, title, notes, category, priority,
                       expiration_date, app_status, app_updated_at, status,
                       submitted_at, updated_at)
    VALUES (@id, @client_id, @title, '', 'To-Do', 1, NULL, 'active',
            @ts, 'queued', @ts, @ts)
  `);
  for (let index = 0; index < 501; index += 1) {
    const id = `task-${String(index).padStart(3, "0")}`;
    insert.run({ id, client_id: id, title: id, ts });
  }

  const first = listTaskPageFromInput({ since: ts, limit: 500 });
  const second = listTaskPageFromInput({
    since: first.nextSince,
    afterId: first.nextAfterId,
    limit: 500,
  });

  assert.equal(first.tasks.length, 500);
  assert.equal(first.nextSince, ts);
  assert.equal(first.nextAfterId, "task-499");
  assert.equal(first.hasMore, true);
  assert.deepEqual(second.tasks.map((task: { id: string }) => task.id), ["task-500"]);
  assert.equal(second.hasMore, false);
});

test("Chief brief uses app active mirror instead of failed queue history", async () => {
  const insert = db.prepare(`
    INSERT INTO tasks (id, client_id, title, notes, category, priority,
                       expiration_date, app_status, app_updated_at, status,
                       submitted_at, updated_at)
    VALUES (@id, @client_id, @title, '', @category, 1, NULL, @app_status,
            @now, @status, @now, @now)
  `);
  const now = new Date().toISOString();
  insert.run({
    id: "queued-task",
    client_id: "queued-client",
    title: "Queued task",
    category: "To-Do",
    app_status: "unknown",
    status: "queued",
    now,
  });
  insert.run({
    id: "running-task",
    client_id: "running-client",
    title: "Running task",
    category: "Household",
    app_status: "unknown",
    status: "running",
    now,
  });
  insert.run({
    id: "failed-task",
    client_id: "failed-client",
    title: "Failed task",
    category: "Household",
    app_status: "active",
    status: "failed",
    now,
  });
  insert.run({
    id: "done-task",
    client_id: "done-client",
    title: "Done task",
    category: "Grocery",
    app_status: "completed",
    status: "done",
    now,
  });

  const brief = buildChiefBrief();

  assert.equal(brief.summary.totalTracked, 4);
  assert.equal(brief.summary.open, 1);
  assert.equal(brief.summary.openSource, "appMirror");
  assert.equal(brief.summary.appActive, 1);
  assert.equal(brief.summary.queueActive, 2);
  assert.equal(brief.summary.historicalFailed, 1);
  assert.deepEqual(
    brief.openTasks.map((task: { status: string }) => task.status).sort(),
    ["failed"]
  );
  assert.equal(brief.actionCandidates.length, 0);
  assert.equal(brief.recentFailed.length, 1);
});

test("Chief brief includeDone includes done rows when app mirror exists", async () => {
  const insert = db.prepare(`
    INSERT INTO tasks (id, client_id, title, notes, category, priority,
                       expiration_date, app_status, app_updated_at, status,
                       submitted_at, updated_at)
    VALUES (@id, @client_id, @title, '', @category, 1, NULL, @app_status,
            @now, @status, @now, @now)
  `);
  const now = new Date().toISOString();
  insert.run({
    id: "active-task",
    client_id: "active-client",
    title: "Active task",
    category: "To-Do",
    app_status: "active",
    status: "queued",
    now,
  });
  insert.run({
    id: "done-task",
    client_id: "done-client",
    title: "Done task",
    category: "Grocery",
    app_status: "completed",
    status: "done",
    now,
  });

  const defaultBrief = buildChiefBrief();
  const includeDoneBrief = buildChiefBrief({ includeDone: true });

  assert.deepEqual(defaultBrief.openTasks.map((task: { id: string }) => task.id), ["active-task"]);
  assert.deepEqual(
    includeDoneBrief.openTasks.map((task: { id: string }) => task.id).sort(),
    ["active-task", "done-task"]
  );
});
