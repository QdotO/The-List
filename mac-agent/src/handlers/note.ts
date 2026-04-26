import type { Handler } from "./index.js";
import { config } from "../config.js";

const MAX_RESULT = 50_000;

export const handleNote: Handler = async (ctx) => {
  const { task, tools } = ctx;

  if (!config.cliBin) {
    return `Saved as note: ${task.title}`;
  }

  try {
    const prompt =
      `Summarize the following note in 1-2 short sentences. ` +
      `Return only the summary, no preamble.\n\n` +
      `Title: ${task.title}\n` +
      (task.notes ? `Body:\n${task.notes}\n` : "");
    const out = await tools.runCli(prompt, { taskId: task.id });
    const summary = out.trim();
    if (!summary) return `Saved as note: ${task.title}`;
    return `Saved as note: ${task.title}\n\nSummary: ${summary}`.slice(
      0,
      MAX_RESULT
    );
  } catch {
    return `Saved as note: ${task.title}`;
  }
};
