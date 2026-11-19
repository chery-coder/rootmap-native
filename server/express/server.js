// RootMap sync server (reference implementation, Node + Express).
//
// Protocol (the Flutter app speaks exactly this):
//   GET  /sync/state  -> {"states": [WordState, ...]}
//   POST /sync/state  -> {"states": [WordState, ...]}  (merged server state)
//        body: {"deviceId": "dev-...", "states": [...]}
//   GET  /health      -> {"ok": true, "words": <count>}
//
// Merge rule: last write wins per word, keyed by `updatedAt`
// (epoch milliseconds). State is kept in memory and persisted to
// ./data.json on every write, so a restart does not lose progress.
// No auth is built in: run behind a reverse proxy / VPN, or add a
// shared-secret header check before exposing this publicly.
// No credentials or tokens are hardcoded here.
//
// Run:  npm install && npm start   (listens on PORT, default 3000)
// Point the app at it: in-app sync settings, e.g. http://192.168.1.10:3000
'use strict';

const express = require('express');
const fs = require('fs');
const path = require('path');

const PORT = Number(process.env.PORT || 3000);
const DATA_FILE = path.join(__dirname, 'data.json');

/** @type {Map<string, object>} en -> WordState */
const states = new Map();

function load() {
  try {
    const raw = JSON.parse(fs.readFileSync(DATA_FILE, 'utf8'));
    for (const s of raw.states || []) {
      if (s && typeof s.en === 'string') states.set(s.en, s);
    }
    console.log(`loaded ${states.size} word states from ${DATA_FILE}`);
  } catch (err) {
    if (err.code !== 'ENOENT') console.warn('could not load data.json:', err.message);
  }
}

function save() {
  const tmp = `${DATA_FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify({ states: [...states.values()] }, null, 1));
  fs.renameSync(tmp, DATA_FILE);
}

/** Last-write-wins merge of incoming states into the server map. */
function merge(incoming) {
  for (const s of incoming || []) {
    if (!s || typeof s.en !== 'string') continue;
    const cur = states.get(s.en);
    const incomingAt = Number(s.updatedAt || 0);
    const curAt = cur ? Number(cur.updatedAt || 0) : -1;
    if (incomingAt >= curAt) states.set(s.en, s);
  }
}

const app = express();
app.use(express.json({ limit: '2mb' }));

app.get('/health', (req, res) => {
  res.json({ ok: true, words: states.size });
});

app.get('/sync/state', (req, res) => {
  res.json({ states: [...states.values()] });
});

app.post('/sync/state', (req, res) => {
  const body = req.body || {};
  merge(body.states);
  save();
  res.json({ states: [...states.values()] });
});

load();
app.listen(PORT, '0.0.0.0', () => {
  console.log(`RootMap sync server listening on http://0.0.0.0:${PORT}`);
});
