import type { Handler } from "./index.js";

const MAX_RESULT = 50_000;

export const handleHousehold: Handler = async (ctx) => {
  const { task, db, tools } = ctx;
  const priorityLabel =
    task.priority >= 2 ? "high" : task.priority === 1 ? "normal" : "low";

  const relatedSupplies = tools.recentTasks(db, task, {
    categories: ["Shopping", "Grocery"],
    withinDays: 7,
  });

  const suppliesBlock = relatedSupplies.length
    ? relatedSupplies
        .map((t) => `- [${t.category}] ${t.title}${t.notes ? ` — ${t.notes}` : ""}`)
        .join("\n")
    : "(none)";

  const prompt =
    `You are helping with a household task.\n\n` +
    `Task title: ${task.title}\n` +
    `Priority: ${priorityLabel}\n` +
    (task.notes ? `Notes:\n${task.notes}\n` : "") +
    `\nRecent related shopping/grocery items (last 7 days) that may be ` +
    `relevant supplies:\n${suppliesBlock}\n\n` +
    `Provide a concise, actionable plan. If any of the recent supplies are ` +
    `relevant, mention them; if something is missing, call it out.`;

  const out = await tools.runCli(prompt, { taskId: task.id });
  return out.trim().slice(0, MAX_RESULT);
};
