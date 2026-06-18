import express from "express";
import { config } from "./config.js";
import { bearerAuth } from "./auth.js";
import { tasksRouter } from "./routes/tasks.js";
import { devicesRouter } from "./routes/devices.js";
import { chiefOfStaffRouter } from "./routes/chiefOfStaff.js";
import { startDispatcher } from "./dispatcher.js";

const app = express();
app.use(express.json({ limit: "256kb" }));

app.get("/healthz", (_req, res) => {
  res.json({ ok: true, service: "thelist-agent" });
});

app.use("/tasks", bearerAuth, tasksRouter);
app.use("/devices", bearerAuth, devicesRouter);
app.use("/chief-of-staff", bearerAuth, chiefOfStaffRouter);

app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  console.error("[server] unhandled error:", err);
  if (res.headersSent) return;
  res.status(500).json({ error: "internal_error" });
});

app.listen(config.port, config.host, () => {
  console.log(
    `[server] thelist-agent listening on http://${config.host}:${config.port}`
  );
  startDispatcher();
});
