import type { Handler } from "./index.js";
import { config } from "../config.js";

export const handleReminder: Handler = async (ctx) => {
  const { task, tools } = ctx;

  if (!config.imessageTo) {
    return "iMessage disabled (no THELIST_AGENT_IMESSAGE_TO configured)";
  }

  let body = `Reminder: ${task.title}`;
  if (task.expiration_date) {
    body += ` (by ${task.expiration_date})`;
  }
  if (task.notes) {
    body += `\n${task.notes}`;
  }

  await tools.sendIMessage(body);
  return `Reminder sent to ${config.imessageTo}`;
};
