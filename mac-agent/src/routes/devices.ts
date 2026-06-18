import { Router } from "express";
import { randomUUID } from "node:crypto";
import { z } from "zod";
import { db } from "../db.js";
import type { DeviceRow } from "../db.js";

export const devicesRouter = Router();

const registerSchema = z.object({
  deviceToken: z.string().min(1).max(200),
  userId: z.string().min(1).max(200).optional(),
});

const getByTokenStmt = db.prepare<[string], DeviceRow>(
  `SELECT * FROM devices WHERE device_token = ?`
);
const listAllStmt = db.prepare<[], DeviceRow>(
  `SELECT * FROM devices ORDER BY registered_at DESC`
);
const upsertStmt = db.prepare(
  `INSERT OR REPLACE INTO devices (id, device_token, user_id, registered_at, updated_at)
   VALUES (?, ?, ?, ?, ?)`
);

function rowToDto(r: DeviceRow) {
  return {
    id: r.id,
    deviceToken: r.device_token,
    userId: r.user_id,
    registeredAt: r.registered_at,
    updatedAt: r.updated_at,
  };
}

devicesRouter.post("/", (req, res) => {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_body", issues: parsed.error.issues });
    return;
  }
  const { deviceToken, userId } = parsed.data;
  const now = new Date().toISOString();
  const existing = getByTokenStmt.get(deviceToken);
  const id = existing?.id ?? randomUUID();
  const registeredAt = existing?.registered_at ?? now;

  upsertStmt.run(id, deviceToken, userId ?? null, registeredAt, now);

  const row = getByTokenStmt.get(deviceToken);
  res.status(201).json(rowToDto(row!));
});

devicesRouter.get("/", (_req, res) => {
  const rows = listAllStmt.all();
  res.json({ devices: rows.map(rowToDto) });
});
