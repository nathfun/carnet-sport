/* Fausse base Cloudflare D1 pour les tests, avec le vrai moteur SQLite de Node et les vraies tables (worker/schema.sql). */
import { readFileSync } from 'node:fs';
process.removeAllListeners('warning');
const { DatabaseSync } = await import('node:sqlite');
export function fakeD1({ ready = false } = {}) {
  const db = new DatabaseSync(':memory:'); db.exec(readFileSync(new URL('../worker/schema.sql', import.meta.url), 'utf8'));
  if (ready) db.exec("INSERT INTO meta VALUES ('ready', '1')");
  const st = (sql, a = []) => ({ bind: (...b) => st(sql, b), first: async () => db.prepare(sql).get(...a) ?? null, all: async () => ({ results: db.prepare(sql).all(...a) }), run: async () => { db.prepare(sql).run(...a); return { success: true }; } });
  return { sql: db, prepare: s => st(s), batch: async L => { const out = []; for (const s of L) out.push(await s.all()); return out; } };
}
