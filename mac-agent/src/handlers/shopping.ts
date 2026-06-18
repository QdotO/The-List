import type { Handler } from "./index.js";

const MAX_RESULT = 50_000;

export const handleShopping: Handler = async (ctx) => {
  const { task, db, tools } = ctx;
  const related = tools.recentTasks(db, task, {
    categories: ["Shopping"],
    withinDays: 7,
  });

  const itemsBlock = [task, ...related]
    .map((t) => `- ${t.title}${t.notes ? ` — ${t.notes}` : ""}`)
    .join("\n");

  const prompt =
    `You are consolidating a shopping list. Given the items below ` +
    `(submitted across the last 7 days), produce a single deduplicated, ` +
    `well-organized shopping list grouped by store section where possible. ` +
    `Merge near-duplicates and combine quantities when sensible. ` +
    `Return only the final list as plain text bullet points.\n\n` +
    `Items:\n${itemsBlock}\n`;

  const out = await tools.runCli(prompt, { taskId: task.id });
  return out.trim().slice(0, MAX_RESULT);
};
