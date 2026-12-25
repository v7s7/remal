// Enough of Cloudflare's D1 database for tests and for the server on this
// computer, made with the SQLite that comes with Node.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';

class Statement {
  constructor(db, sql, values = []) { Object.assign(this, { db, sql, values }); }
  bind(...values) {
    if (values.some((v) => v === undefined)) throw new Error('D1 takes no undefined value');
    return new Statement(this.db, this.sql, values);
  }
  now() {
    const s = this.db.prepare(this.sql);
    return /^\s*(SELECT|WITH)|\bRETURNING\b/i.test(this.sql) ? { results: s.all(...this.values).map((r) => ({ ...r })) } : (s.run(...this.values), { results: [] });
  }
  async all() { return this.now(); }
  async run() { return this.now(); }
  async first() { return this.now().results[0] ?? null; }
}

export function openD1(file = ':memory:', schema = readFileSync(new URL('./schema.sql', import.meta.url), 'utf8')) {
  const db = new DatabaseSync(file);
  db.exec(schema);
  return {
    prepare: (sql) => new Statement(db, sql),
    // all or nothing, like D1
    async batch(list) {
      db.exec('BEGIN');
      try {
        const out = list.map((s) => s.now());
        db.exec('COMMIT');
        return out;
      } catch (e) {
        db.exec('ROLLBACK');
        throw e;
      }
    },
  };
}
