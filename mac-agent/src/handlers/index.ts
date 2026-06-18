import type Database from "better-sqlite3";
import type { TaskRow } from "../db.js";
import { runCli } from "../integrations/copilotCli.js";
import { sendIMessage } from "../integrations/imessage.js";
import { gatherRelated } from "./crossCategory.js";
import { handleTodo } from "./todo.js";
import { handleNote } from "./note.js";
import { handleReminder } from "./reminder.js";
import { handleShopping } from "./shopping.js";
import { handleGrocery } from "./grocery.js";
import { handleHousehold } from "./household.js";

export interface HandlerTools {
  runCli: typeof runCli;
  sendIMessage: typeof sendIMessage;
  recentTasks: typeof gatherRelated;
}

export interface HandlerContext {
  task: TaskRow;
  db: Database.Database;
  tools: HandlerTools;
}

export type Handler = (ctx: HandlerContext) => Promise<string>;

export function getHandler(category: string): Handler {
  switch (category) {
    case "Shopping":
      return handleShopping;
    case "Grocery":
      return handleGrocery;
    case "Household":
      return handleHousehold;
    case "Note":
      return handleNote;
    case "Reminder":
      return handleReminder;
    case "To-Do":
      return handleTodo;
    default:
      return handleTodo;
  }
}
