const express = require("express");
const mongoose = require("mongoose");

const router = express.Router();

// mongoose.connection.readyState: 0 disconnected, 1 connected, 2 connecting, 3 disconnecting
const DB_STATES = ["disconnected", "connected", "connecting", "disconnecting"];

router.get("/", (req, res) => {
  const dbState = mongoose.connection.readyState;
  const healthy = dbState === 1;

  res.status(healthy ? 200 : 503).json({
    status: healthy ? "ok" : "unavailable",
    uptimeSeconds: Math.round(process.uptime()),
    timestamp: new Date().toISOString(),
    database: DB_STATES[dbState] || "unknown",
  });
});

module.exports = router;
