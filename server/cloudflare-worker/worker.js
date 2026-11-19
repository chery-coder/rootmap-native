// RootMap sync Worker (Cloudflare Workers + D1) — reference implementation.
// Same protocol as server/express:
//   GET  /sync/state  -> {"states": [...]}
//   POST /sync/state  -> {"states": [...]} (merged server state)
//   GET  /health      -> {"ok": true, "words": N}
//
// Merge rule: last write wins per word on `updated_at` (epoch ms).
// D1 table (see schema.sql):
//   word_state(en TEXT PRIMARY KEY, unlocked INTEGER, favorite INTEGER,
//              note TEXT, updated_at INTEGER)
//
// Deploy:
//   npx wrangler d1 create rootmap-sync
//   # put the returned database_id into wrangler.toml
//   npx wrangler d1 execute rootmap-sync --file=schema.sql
//   npx wrangler deploy
// No credentials or tokens are hardcoded here. Add a shared-secret
// check (e.g. an `Authorization: Bearer ...` header compared against
// a Worker secret) before exposing this publicly.

function toJson(row) {
  return {
    en: row.en,
    unlocked: row.unlocked === 1,
    favorite: row.favorite === 1,
    note: row.note ?? '',
    updatedAt: row.updated_at,
  };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const db = env.DB;

    if (url.pathname === '/health') {
      const row = await db.prepare('SELECT COUNT(*) AS n FROM word_state').first();
      return Response.json({ ok: true, words: row?.n ?? 0 });
    }

    if (url.pathname === '/sync/state' && request.method === 'GET') {
      const { results } = await db.prepare('SELECT * FROM word_state').all();
      return Response.json({ states: (results ?? []).map(toJson) });
    }

    if (url.pathname === '/sync/state' && request.method === 'POST') {
      let body = {};
      try {
        body = await request.json();
      } catch {
        return Response.json({ error: 'invalid JSON' }, { status: 400 });
      }
      const incoming = Array.isArray(body.states) ? body.states : [];
      const stmts = [];
      for (const s of incoming) {
        if (!s || typeof s.en !== 'string') continue;
        // Last write wins: only overwrite when the incoming timestamp
        // is >= the stored one.
        stmts.push(
          db
            .prepare(
              `INSERT INTO word_state (en, unlocked, favorite, note, updated_at)
               VALUES (?, ?, ?, ?, ?)
               ON CONFLICT(en) DO UPDATE SET
                 unlocked = excluded.unlocked,
                 favorite = excluded.favorite,
                 note = excluded.note,
                 updated_at = excluded.updated_at
               WHERE excluded.updated_at >= word_state.updated_at`,
            )
            .bind(
              s.en,
              s.unlocked ? 1 : 0,
              s.favorite ? 1 : 0,
              s.note ?? '',
              Number(s.updatedAt || 0),
            ),
        );
      }
      if (stmts.length > 0) await db.batch(stmts);
      const { results } = await db.prepare('SELECT * FROM word_state').all();
      return Response.json({ states: (results ?? []).map(toJson) });
    }

    return Response.json({ error: 'not found' }, { status: 404 });
  },
};
