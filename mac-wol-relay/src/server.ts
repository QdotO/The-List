import express from "express";
import { z } from "zod";
import { config } from "./config.js";
import { bearerAuth } from "./auth.js";
import { sendMagicPacket, normalizeMac } from "./wol.js";

const app = express();
app.use(express.json({ limit: "64kb" }));

app.get("/healthz", (_req, res) => {
  res.json({ ok: true, service: "wol-relay" });
});

const wakeSchema = z.object({
  mac: z.string(),
  broadcasts: z.array(z.string()).optional(),
  port: z.number().int().min(1).max(65535).optional(),
});

app.post("/wake", bearerAuth, async (req, res) => {
  const parsed = wakeSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: "invalid_request", details: parsed.error.flatten() });
    return;
  }

  const { mac, broadcasts: reqBroadcasts, port: reqPort } = parsed.data;

  const normalizedMac = normalizeMac(mac);
  if (!normalizedMac) {
    res.status(400).json({ error: "invalid_mac" });
    return;
  }

  const broadcasts = reqBroadcasts ?? config.broadcasts;
  const port = reqPort ?? config.portUdp;

  await sendMagicPacket(normalizedMac, broadcasts, port);

  res.json({ ok: true, mac: normalizedMac, sentTo: broadcasts });
});

app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  console.error("[server] unhandled error:", err);
  if (res.headersSent) return;
  res.status(500).json({ error: "internal_error" });
});

app.listen(config.port, config.host, () => {
  console.log(
    `[server] wol-relay listening on http://${config.host}:${config.port}`
  );
});
