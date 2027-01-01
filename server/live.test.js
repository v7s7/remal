// What the owner sets for everybody, who may do it, and what is counted.
import test from 'node:test';
import assert from 'node:assert/strict';
import { openD1 } from './d1.js';
import { handle } from './lists.js';
import { newCode, out, storing } from './admin.js';
import { SETTINGS } from './live.js';

const DAY = 86400000, today = 20842;
function world() {
  const db = openD1(), w = {
    db, at: 0,
    async ask(p, path, body) {
      const r = await handle(new Request(`http://x${path}`, { method: body ? 'POST' : 'GET', headers: p ? { authorization: `Bearer ${p.id}.${p.key}` } : {}, body: body && JSON.stringify(body) }), db, today * DAY + 9 * 3600000 + w.at, { WORLD: 'on' });
      return { status: r.status, ...(await r.json()) };
    },
    person: (n) => ({ id: `p${String(n).padStart(11, '0')}`, key: String(n).padStart(4, '0').repeat(6) }),
    admin: (p, more) => w.ask(p, '/v1/admin', { rules: 1, day: today, me: { name: 'a', stars: 3 }, ...more }),
    sql: async (q) => (await db.prepare(q).all()).results,
  };
  return w;
}

test('a code makes one player an admin, once, and only for thirty days', async () => {
  const w = world(), me = w.person(1), thief = w.person(2), code = newCode();
  assert.match(code, /^[2-9A-HJKMNP-Z]{10}$/);
  assert.deepEqual([(await w.admin(me)).status, (await w.admin(me, { code })).status], [403, 403], 'no code was made');
  await w.sql(await storing(code, today));
  assert.ok(!JSON.stringify(await w.sql('SELECT * FROM settings')).includes(code), 'only its hash is stored');
  for (const wrong of ['', 'code', newCode(), 7, null, {}]) assert.equal((await w.admin(thief, { code: wrong })).status, 403, String(wrong));
  // as he writes it: small letters and a line in the middle
  const r = await w.admin(me, { code: `${code.slice(0, 5)}-${code.slice(5)}`.toLowerCase() });
  assert.equal(r.status, 200);
  assert.equal((await w.admin(thief, { code })).status, 403, 'it works once');
  assert.equal((await w.admin(thief, { set: { walk: 'back' } })).status, 403);
  assert.equal((await w.admin({ ...me, key: 'x'.repeat(24) }, {})).status, 401, 'his number alone is worth nothing');
  assert.equal((await w.admin(me)).status, 200);

  const old = newCode();
  await w.sql(await storing(old, today - 31));
  assert.equal((await w.admin(thief, { code: old })).status, 403, 'too old');
  await w.sql(out(me.id));
  assert.equal((await w.admin(me)).status, 403);
  assert.throws(() => out("x' OR 1=1"));
});

test('everybody walks forward, whatever was set before', async () => {
  const w = world(), me = w.person(1), code = newCode();
  await w.sql("INSERT INTO settings (name, value, at, who) VALUES ('walk', 'back', 1, 'x')");
  assert.deepEqual((await w.ask(null, '/v1/now')).now, { walk: 'ahead' });
  await w.sql(await storing(code, today));
  assert.equal((await w.admin(me, { code, set: { walk: 'back' } })).status, 400);
});

test('what he sets is there for every phone within 20 seconds', async (t) => {
  // at present there is nothing to choose from: a second way, only for this test
  SETTINGS.walk.push('back');
  t.after(() => SETTINGS.walk.pop());
  const w = world(), me = w.person(1), code = newCode();
  assert.deepEqual(await w.ask(null, '/v1/now'), { status: 200, day: today, now: { walk: 'ahead' }, every: 120 });
  await w.sql(await storing(code, today));
  const r = await w.admin(me, { code, set: { walk: 'back' } });
  assert.deepEqual([r.status, r.now], [200, { walk: 'back' }]);
  assert.deepEqual((await w.ask(null, '/v1/now')).now, { walk: 'back' });
  for (const set of [{ walk: 'up' }, { code: 'x' }, { toString: 'x' }, {}, null, 'walk', { walk: 'ahead', gold: 5 }]) assert.equal((await w.admin(me, { set })).status, 400, JSON.stringify(set));
  // another copy of the server wrote it down: this one sees it after 20 seconds
  await w.sql("UPDATE settings SET value = 'ahead' WHERE name = 'walk'");
  assert.equal((await w.ask(null, '/v1/now')).now.walk, 'back');
  w.at = 21000;
  assert.equal((await w.ask(null, '/v1/now')).now.walk, 'ahead');
  // nonsense in the database is the usual way, and without the database the last one stays
  await w.sql("UPDATE settings SET value = 'sideways' WHERE name = 'walk'");
  w.at = 42000;
  assert.equal((await w.ask(null, '/v1/now')).now.walk, 'ahead');
  await w.admin(me, { set: { walk: 'back' } });
  await w.sql('DROP TABLE settings');
  w.at = 80000;
  assert.deepEqual((await w.ask(null, '/v1/now?d&b=ios14')).now, { walk: 'back' });
});

test('with many players the phones ask less often, so that the free plan is enough', async () => {
  const w = world();
  for (const [phones, every] of [[0, 120], [1200, 120], [5000, 500], [90000, 3600]]) {
    w.at += 21000;
    await w.sql(`INSERT OR REPLACE INTO counts VALUES ('d', ${today}, ${phones})`);
    assert.equal((await w.ask(null, '/v1/now')).every, every);
    // twenty minutes of play for each of them, and three more questions
    if (every < 3600) assert.ok(phones * (1200 / every + 3) < 40000);
  }
});

test('phones are counted, and nothing says which ones', async () => {
  const w = world(), me = w.person(1), code = newCode();
  for (const q of ['d&w&m&n&b=ios14', 'd&w&b=ios14', 'd&b=android14', '', 'b=ios14', 'd&b=evil99999', 'd&b=ios14%27--']) assert.equal((await w.ask(null, `/v1/now?${q}`)).status, 200);
  await w.sql(await storing(code, today));
  const r = await w.admin(me, { code });
  assert.deepEqual([r.days.at(-1), r.days.length, r.week, r.month, r.fresh], [5, 14, 2, 1, 1]);
  assert.deepEqual(r.builds, [['ios 14', 2], ['android 14', 1]]);
  assert.deepEqual([r.players, r.logins, r.groups, r.road, r.hidden], [1, 0, 0, 0, 0]);
  assert.deepEqual((await w.sql("SELECT name FROM pragma_table_info('counts')")).map((c) => c.name), ['what', 'term', 'n']);
});

test('who deletes everything about himself is no admin any more', async () => {
  const w = world(), me = w.person(1), code = newCode();
  await w.sql(await storing(code, today));
  assert.equal((await w.admin(me, { code })).status, 200);
  assert.equal((await w.ask(me, '/v1/delete', { rules: 1 })).status, 200);
  assert.deepEqual(await w.sql('SELECT * FROM admins'), []);
});
