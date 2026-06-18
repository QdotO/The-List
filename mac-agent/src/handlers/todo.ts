import type { Handler } from "./index.js";

const MAX_RESULT = 50_000;

export const handleTodo: Handler = async (ctx) => {
  const { task, tools } = ctx;
  const priorityLabel =
    task.priority >= 2 ? "high" : task.priority === 1 ? "normal" : "low";

  const prompt =
    `You are an assistant helping with a personal to-do task.\n\n` +
    `Title: ${task.title}\n` +
    `Priority: ${priorityLabel}\n` +
    (task.notes ? `Notes:\n${task.notes}\n` : "") +
    `\nProvide a clear, actionable plan or answer for this task. ` +
    `Be concise and practical.`;

  const out = await tools.runCli(prompt, { taskId: task.id });
  return out.trim().slice(0, MAX_RESULT);
};
