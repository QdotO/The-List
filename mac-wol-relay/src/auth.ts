import type { NextFunction, Request, Response } from "express";
import { timingSafeEqual } from "node:crypto";
import { config } from "./config.js";

const expected = Buffer.from(config.token, "utf8");

export function bearerAuth(req: Request, res: Response, next: NextFunction): void {
  const header = req.header("authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header);
  if (!match) {
    res.status(401).json({ error: "missing_bearer_token" });
    return;
  }
  const presented = Buffer.from(match[1]!, "utf8");
  if (
    presented.length !== expected.length ||
    !timingSafeEqual(presented, expected)
  ) {
    res.status(401).json({ error: "invalid_token" });
    return;
  }
  next();
}
