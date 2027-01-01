import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { handle, weekOf } from './lists.js';
import { A_DAY, LEVELS, average, draw, mostStars } from './world.js';
import { LANDS } from './lands.js';
import { decide, list } from './names.js';
import { rude } from './words.js';
import { openD1 } from './d1.js';

const DAY = 86400000, MINUTE = 60000, noon = (day) => day * DAY + 9 * 3600000;
/** A Sunday, a good while after the game began: the week is 20842 to 20848. */
const SUNDAY = 20842;
const schema = readFileSync(new URL('./schema.sql', import.meta.url), 'utf8'), readme = readFileSync(new URL('./README.md', import.meta.url), 'utf8');
/** The live database as it is before the new part: without the new tables and columns. */
const before = schema.slice(0, schema.indexOf('-- Finished lists')).replace(/made INTEGER NOT NULL,\n[\s\S]*?\n\) WITHOUT ROWID;/, 'made INTEGER NOT NULL\n) WITHOUT ROWID;');

class World {
  constructor(env = { WORLD: 'on' }, db = openD1()) {
    Object.assign(this, { env, day: SUNDAY, at: 0, n: 0, asked: [] });
    this.raw = db;
    this.db = { batch: db.batch, prepare: (sql) => { this.asked.push(sql); return db.prepare(sql); } };
  }
  person(name, land = 'bh', stars = 0) { const n = ++this.n; return { name, land, stars, id: `p${String(n).padStart(11, '0')}`, key: String(n).padStart(4, '0').repeat(6) }; }
  async ask(who, path, body) {
    const r = await handle(new Request(`http://x${path}`, { method: body ? 'POST' : 'GET', headers: who ? { authorization: `Bearer ${who.id}.${who.key}` } : {}, body: body ? JSON.stringify(body) : undefined }), this.db, noon(this.day) + this.at, this.env);
    return { status: r.status, cache: r.headers.get('cache-control'), ...(await r.json()) };
  }
  sync(p, more) { return this.ask(p, '/v1/sync', { rules: 1, day: this.day, me: { name: p.name, hero: 1, outfit: 2, frame: 3, face: 5, road: 700, wins: 4, stars: p.stars, land: p.land, ...more } }); }
  look(land = '') { return this.ask(null, `/v1/world?land=${land}`); }
  report(by, who, why = 'name') { return this.ask(by, '/v1/report', { who: who.id, why }); }
  /** So many players of a country who have been here for a week. */
  async team(land, count, stars, name = land) {
    const all = [], day = this.day;
    for (let i = 0; i < count; i++) all.push(this.person(`${name} ${i}`, land, typeof stars === 'function' ? stars(i) : stars));
    this.day = day - 7;
    for (const p of all) await this.sync(p);
    this.day = day;
    for (const p of all) await this.sync(p);
    return all;
  }
  /** Ten minutes later the lists are counted again. */
  later() { this.at += 10 * MINUTE; }
  row(p) { return this.raw.prepare('SELECT * FROM players WHERE id = ?').bind(p.id).first(); }
  async all(sql) { return (await this.raw.prepare(sql).all()).results; }
}

// ---- the switch, and the live database ----

/** A few days of three players. The hash is that of the answers of the server as it was online before this part. Only
 *  `face`, the picture in the frame, came later: it is taken out of the answers again. */
async function story(db, env) {
  const run = 'A'.repeat(300), out = [], codes = [];
  const ask = async (n, day, path, body) => {
    const r = await handle(new Request(`http://x${path.replace(/#(\d)/, (_, i) => codes[i])}`, { method: body ? 'POST' : 'GET', headers: n ? { authorization: `Bearer player00000${n}.${String(n).repeat(22)}` } : {}, body: body && JSON.stringify(body) }), db, noon(day), env);
    let text = (await r.text()).replaceAll(',"face":0', '');
    const made = JSON.parse(text).groups?.at(-1)?.code;
    if (path === '/v1/groups' && made) codes.push(made);
    codes.forEach((c, i) => { text = text.replaceAll(c, `#${i}`); });
    out.push(`${path} ${r.status} ${r.headers.get('cache-control')} ${text}`);
  };
  const me = (name, stars, more) => ({ rules: 1, day: 20812, me: { name, hero: 1, outfit: 2, frame: 3, road: 1240, stars, wins: 4, land: 'bh' }, ...more });
  await ask(1, 20812, '/v1/groups', me('عزيز', 36, { name: 'ربع الجمعة', days: [{ day: 20812, points: 900, run }] }));
  await ask(0, 20812, '/v1/groups/#0');
  await ask(2, 20812, '/v1/groups/#0/join', me('fuck', 1000));
  await ask(2, 20812, '/v1/sync', me('fuck', 1001, { month: { month: 24323, metres: 700 } }));
  await ask(1, 20815, '/v1/sync', me('عزيز', 40, { day: 20815 }));
  await ask(1, 20815, '/v1/report', { who: 'player000002', why: 'name' });
  await ask(1, 20815, '/v1/report', me('عزيز', 40, { who: 'player000002', why: 'name' }));
  await ask(1, 20815, '/v1/run?player=player000002&day=20812');
  await ask(2, 20815, '/v1/groups/#0/leave', me('fuck', 12));
  await ask(2, 20815, '/v1/delete', {});
  await ask(1, 20815, '/v1/sync', me('عزيز', 41, { day: 20815 }));
  return out;
}
const OLD = 'a17bfb33c695768a63f167f3c12ee60efaf2af30a4649427f76e61e7bef7553c', hash = (out) => createHash('sha256').update(out.join('\n')).digest('hex');
const columns = async (db) => (await Promise.all(['players', 'boards', 'matches', 'reports'].map(async (t) => (await db.prepare(`SELECT '${t}' AS t, name, type, "notnull", dflt_value, pk FROM pragma_table_info('${t}')`).all()).results))).flat().map((c) => JSON.stringify(c)).sort();
/** The commands of the README for the live database, without what only looks. */
const steps = [...readme.slice(readme.indexOf('## The countries and the world'), readme.indexOf('### Reported names')).matchAll(/^ +npx wrangler .*--command "(.*)"$/gm)].map((m) => m[1]);

test('switched off, every answer is the old one byte for byte, with and without the new tables', async () => {
  assert.ok(!before.includes('land') && !before.includes('boards') && before.includes('CREATE TABLE IF NOT EXISTS saves'));
  for (const env of [{}, { WORLD: 'off' }, { WORLD: 'ON ' }]) {
    for (const db of [openD1(':memory:', before), openD1()]) {
      const out = await story(db, env);
      assert.equal(hash(out), OLD, out.join('\n'));
    }
  }
  // the new question does not even open the database
  const r = await handle(new Request('http://x/v1/world?land=bh'), null, noon(20812));
  assert.deepEqual([r.status, await r.json()], [200, { day: 20812, world: null }]);
});

test('the commands of the README make the live database ready while the old server runs', async () => {
  const db = openD1(':memory:', before), old = new World({}, db), p = old.person('عزيز', 'bh', 50);
  await old.sync(p);
  assert.equal(steps.length, 3);
  for (const s of steps) {
    for (const one of s.split(';').filter((x) => x.trim())) await db.prepare(one).run();
    assert.equal((await old.sync(p)).status, 200);
  }
  assert.deepEqual(await columns(db), await columns(openD1()));
  assert.equal(hash(await story(db, {})), OLD);
  const w = new World({ WORLD: 'on' }, db);
  assert.equal((await w.sync(p)).world.all.at, 1);
});

test('the column for the picture comes first, and the old server goes on meanwhile', async () => {
  const live = before.replace(/  face .*\n/, ''), db = openD1(':memory:', live), command = /^ +npx wrangler .*--command "(ALTER TABLE players ADD COLUMN face .*)"$/m.exec(readme)[1];
  assert.ok(!live.includes('face') && before.includes('face'));
  // a player from before, as the server that is online wrote him down
  await db.prepare("INSERT INTO players (id, key, made, name, hero, frame) VALUES ('p00000000009', 'x', 20812, 'بدر', 2, 1)").run();
  await db.prepare(command).run();
  assert.deepEqual(await columns(db), await columns(openD1(':memory:', before)));
  assert.equal((await db.prepare("SELECT face FROM players WHERE id = 'p00000000009'").first()).face, 0);
  const w = new World({}, db), p = w.person('عزيز'), look = async (face) => (await w.ask(p, '/v1/groups', { rules: 1, day: w.day, name: 'ربع', me: { name: 'عزيز', hero: 1, face } })).groups.at(-1).members[0].face;
  // an older game sends none, and nonsense counts as none
  assert.deepEqual([await look(7), await look(undefined), await look(16), await look(-1), await look('lion')], [7, 0, 16, 0, 0]);
});

test('who wants to be gone is gone from the new tables too when the switch is off again', async () => {
  const w = new World(), a = w.person('عزيز', 'bh', 40), b = w.person('بدر', 'bh', 50);
  for (const p of [a, b, a]) await w.sync(p);
  await w.report(b, a);
  w.env = {};
  assert.equal((await w.ask(a, '/v1/delete', {})).gone, true);
  assert.equal((await w.all('SELECT * FROM reports')).length, 0);
  assert.ok(!(await w.all('SELECT body FROM boards')).some((r) => r.body.includes(a.id) || r.body.includes('عزيز')));
});

// ---- his country ----

test('a country: only real ones, the first choice at once, another after thirty days', async () => {
  assert.equal(LANDS.size, 249);
  assert.ok([...LANDS].every((l) => /^[a-z]{2}$/.test(l)));
  const w = new World(), p = w.person('عزيز', 'xx', 10), land = async (l) => (await w.sync(p, { land: l })).world.land;
  for (const l of ['xx', 'BH', 'bahrain', '', null, 7, ['bh'], undefined, '__proto__']) assert.equal(await land(l), '');
  assert.equal(await land('bh'), 'bh');
  assert.equal(await land('sa'), 'bh');
  w.day += 5;
  assert.equal(await land('sa'), 'bh', 'after 5 days');
  assert.equal(await land(''), 'bh', 'a new phone that does not know it yet');
  w.day += 24;
  assert.equal(await land('sa'), 'bh', 'after 29 days');
  w.day += 2;
  assert.equal(await land('sa'), 'sa', 'after 31 days');
  assert.equal(await land('bh'), 'sa', 'and again only after thirty');
});

test('without a country he sees the lists and is in none of them', async () => {
  const w = new World();
  await w.team('bh', 3, 50);
  w.later();
  const p = w.person('ضيف', '', 90), { world } = await w.sync(p);
  assert.deepEqual([world.land, world.stars, world.mine, world.few, world.match], ['', 0, null, null, null]);
  assert.deepEqual([world.all.at, world.all.count, world.all.next, world.all.top.length], [0, 3, null, 3]);
  w.later();
  assert.equal((await w.look()).world.all.count, 3);
  // also an older game that does not know countries, among friends as before
  const r = await w.ask(p, '/v1/groups', { rules: 1, day: w.day, name: 'ربع', me: { name: 'ضيف', stars: 90 } });
  assert.deepEqual([r.groups[0].members[0].stars, r.world.all.at], [90, 0]);
});

test('anybody may look, nothing about him is kept, and he does not make it expensive', async () => {
  const w = new World();
  await w.team('bh', 21, (i) => 40 + i);
  await w.team('sa', 20, 50);
  w.later();
  const full = await w.look('bh'), mine = await w.sync(w.person('x', ''));
  assert.deepEqual([full.status, full.day, full.cache], [200, SUNDAY, 'public, max-age=60']);
  assert.deepEqual(Object.keys(full.world), Object.keys(mine.world));
  assert.deepEqual([full.world.land, full.world.mine.at, full.world.mine.next, full.world.mine.count, full.world.all.at, full.world.all.next], ['bh', 0, null, 21, 0, null]);
  assert.equal(full.world.match.b, 'sa');
  for (const l of ['', 'xx', 'BH']) assert.equal((await w.look(l)).world.mine, null);
  assert.deepEqual((await w.look('om')).world.mine, { at: 0, count: 0, next: null, top: [] });
  w.asked = [];
  for (let i = 0; i < 50; i++) await w.look(['bh', 'sa', 'kw', ''][i % 4]);
  assert.deepEqual(new Set(w.asked).size, 1, 'one question to the stored lists, and nothing written');
  w.later();
  w.asked = [];
  for (let i = 0; i < 50; i++) await w.look('bh');
  assert.equal(w.asked.filter((q) => q.includes('AS steps')).length, 2, 'counted once in ten minutes');
  assert.equal((await w.all('SELECT COUNT(*) AS n FROM players'))[0].n, 42);
});

// ---- places ----

test('places come from the stars, equal stars share one, and the next is named', async () => {
  const w = new World();
  await w.team('bh', 1, 80, 'بدر');
  await w.team('bh', 2, 60, 'سعود');
  await w.team('sa', 1, 70, 'فهد');
  const p = (await w.team('bh', 1, 60, 'عزيز'))[0], low = (await w.team('sa', 1, 10, 'هند'))[0];
  w.later();
  let { world } = await w.sync(p);
  assert.deepEqual([world.stars, world.mine.at, world.mine.count, world.mine.next], [60, 2, 4, { name: 'بدر 0', need: 21 }]);
  assert.deepEqual([world.all.at, world.all.count, world.all.next], [3, 6, { name: 'فهد 0', need: 11 }]);
  assert.deepEqual(world.mine.top.map((r) => r.stars), [80, 60, 60, 60]);
  assert.deepEqual(world.mine.top.find((r) => r.id === p.id), { id: p.id, name: 'عزيز 0', hero: 1, outfit: 2, frame: 3, face: 5, stars: 60, road: 700, wins: 4, land: 'bh', medals: [0, 0, 0] });
  assert.deepEqual([(await w.sync(low)).world.all.at, (await w.sync(low)).world.mine.at], [6, 2]);
  // his new stars count at once, although the lists are the stored ones
  p.stars = 81;
  ({ world } = await w.sync(p));
  assert.deepEqual([world.mine.at, world.mine.next, world.mine.top[0].id, world.mine.top.length], [1, null, p.id, 4]);
  assert.equal((await w.look('bh')).world.mine.top[0].stars, 80);
});

test('ten in a list, and somebody new is behind them until he is counted', async () => {
  const w = new World();
  await w.team('bh', 14, (i) => 20 + i);
  w.later();
  await w.look();
  const p = w.person('جديد', 'bh', 3), { world } = await w.sync(p);
  assert.deepEqual([world.mine.at, world.mine.count, world.mine.next.need, world.mine.top.length], [15, 15, 18, 10]);
  assert.ok(!world.mine.top.some((r) => r.id === p.id));
  assert.deepEqual(world.few, { count: 15, need: 20 });
  // the very first of a country sees himself
  const q = w.person('أول', 'om', 5), first = (await w.sync(q)).world;
  assert.deepEqual([first.mine.at, first.mine.count, first.mine.next, first.mine.top.map((r) => r.id), first.few], [1, 1, null, [q.id], { count: 1, need: 20 }]);
});

test('the furthest road: places, who is next, and only what somebody can have walked', async () => {
  const w = new World(), walk = async (p, road) => (await w.sync(p, { road })).world.far, all = [];
  for (const [name, land, road] of [['بدر', 'bh', 2400], ['فهد', 'sa', 1900], ['سعود', 'bh', 900], ['هند', 'bh', 0], ['غش', 'sa', 99999], ['عزيز', 'bh', 900]]) {
    const p = w.person(name, land, 10);
    all.push([p, road]);
    await walk(p, road);
  }
  w.later();
  const me = all.at(-1)[0], far = await walk(me, 900);
  assert.deepEqual([far.mine.at, far.mine.count, far.mine.next], [2, 3, { name: 'بدر', need: 1501 }]);
  assert.deepEqual([far.all.at, far.all.count, far.all.next], [3, 4, { name: 'فهد', need: 1001 }]);
  assert.deepEqual(far.all.top.map((r) => [r.name, r.road]), [['بدر', 2400], ['فهد', 1900], ['سعود', 900], ['عزيز', 900]]);
  assert.deepEqual(far.all.top[1].medals, [0, 0, 0]);
  // a new best counts at once; nobody is above him any more
  const now = await walk(me, 2401);
  assert.deepEqual([now.mine.at, now.mine.next, now.mine.top[0].id, now.all.top.length], [1, null, me.id, 4]);
  // who has not walked, and who sends nonsense, sees the lists and is in none
  for (const [p, road] of [all[3], all[4]]) {
    const f = await walk(p, road);
    assert.deepEqual([f.all.at, f.all.next, f.all.top.some((r) => r.id === p.id)], [0, null, false]);
  }
  assert.equal((await w.look('bh')).world.far.mine.count, 3);
  assert.equal((await w.look()).world.far.mine, null);
});

test('the furthest road with many: the first ten are exact, and behind them nobody is further ahead than he is', async () => {
  const w = new World(), people = Array.from({ length: 60 }, (_, i) => [w.person(`p${i}`, i % 3 ? 'bh' : 'sa', 10), 100 + ((i * 7919) % 1501)]);
  for (const [p, road] of people) await w.sync(p, { road });
  w.later();
  for (const [p, road] of people) {
    const { far } = (await w.sync(p, { road })).world;
    for (const [list, who] of [[far.all, people], [far.mine, people.filter(([q]) => q.land === p.land)]]) {
      const order = who.map(([, r]) => r).sort((a, b) => b - a), place = 1 + order.filter((r) => r > road).length;
      assert.deepEqual(list.top.map((r) => r.road), order.slice(0, 10));
      assert.equal(list.count, who.length);
      // places behind the tenth are counted in steps of 25 metres
      if (place <= 10) assert.equal(list.at, place); else assert.ok(list.at > 10 && list.at <= place && list.at >= 1 + order.filter((r) => r >= road + 25).length, `${list.at} for ${place}`);
      if (place > 1) {
        const other = people.find(([q]) => q.name === list.next.name);
        assert.equal(list.next.need, other[1] - road + 1);
        assert.ok(list.next.need > 1 && list.next.need < 200);
      } else assert.equal(list.next, null);
    }
  }
});

test('as far as the tenth: both have the tenth place', async () => {
  const w = new World(), all = Array.from({ length: 12 }, (_, i) => [w.person(`p${i}`, 'bh', 10), i < 9 ? 2000 - i : 1500]);
  for (const [p, road] of all) await w.sync(p, { road });
  w.later();
  for (const [p, road] of all.slice(9)) {
    const { at, top, next } = (await w.sync(p, { road })).world.far.mine;
    assert.deepEqual([at, top.length, next], [10, 10, { name: 'p8', need: 493 }]);
  }
});

test('the lists of the server from before the road are no trouble', async () => {
  const w = new World(), p = w.person('عزيز', 'bh', 10);
  await w.sync(p);
  const rows = await w.all('SELECT name, body FROM boards');
  for (const { name, body } of rows) {
    const old = JSON.parse(body);
    delete old.far;
    await w.raw.prepare('UPDATE boards SET body = ? WHERE name = ?').bind(JSON.stringify(old), name).run();
  }
  assert.deepEqual((await w.sync(p)).world.far.all.top.map((r) => r.id), [p.id]);
  assert.equal((await w.ask(p, '/v1/delete', {})).gone, true);
  w.later();
  assert.deepEqual((await w.look('bh')).world.far.all, { at: 0, count: 0, next: null, top: [] });
});

test('medals of the friends stand in the lists', async () => {
  const w = new World(), [a, b] = await w.team('bh', 2, 50), run = 'A'.repeat(300);
  const me = (p, more) => ({ rules: 1, day: w.day, me: { name: p.name, stars: 50, land: 'bh' }, ...more });
  const code = (await w.ask(a, '/v1/groups', me(a, { name: 'ربع', days: [{ day: w.day, points: 900, run }] }))).groups[0].code;
  await w.ask(b, `/v1/groups/${code}/join`, me(b, { days: [{ day: w.day, points: 500, run }] }));
  w.day += 8;
  await w.sync(a);
  w.later();
  assert.deepEqual((await w.look('bh')).world.mine.top.map((r) => [r.id, r.medals]), [[a.id, [1, 0, 0]], [b.id, [0, 0, 0]]]);
});

// ---- countries ----

test('a country counts from twenty players on, by the average of its best twenty', async () => {
  const w = new World();
  const sa = await w.team('sa', 19, 100);
  await w.team('bh', 25, (i) => (i < 5 ? 1 : 60 + i));
  await w.team('kw', 20, (i) => (i ? 40 : 45));
  w.later();
  let { world } = await w.sync(sa[0]);
  assert.deepEqual([world.lands, world.few, world.match, world.mine.count], [[{ land: 'bh', stars: 75, count: 25 }, { land: 'kw', stars: 40, count: 20 }], { count: 19, need: 20 }, null, 19]);
  await w.sync(w.person('العشرون', 'sa', 20));
  w.later();
  ({ world } = await w.sync(sa[0]));
  assert.deepEqual([world.lands[0], world.few], [{ land: 'sa', stars: 96, count: 20 }, null]);
  assert.equal(average([[10, 30], [5, 9]]), 10);
  assert.equal(average([[10, 1], [5, 19], [4, 7]]), 5);
});

// ---- how many stars can be true ----

test('no more stars than the game has', async () => {
  // the same number of levels as the game itself
  assert.equal(readFileSync(new URL('../lib/core/levels.dart', import.meta.url), 'utf8').match(/^ +LevelDef\(\d+, \d+,/gm).length, LEVELS);
  assert.equal(mostStars(20811), 280 + 3, 'one day may already be tomorrow');
  assert.equal(mostStars(20812 + 9), 210 + 70 + 3 * 11);
  const w = new World(), p = w.person('عزيز', 'bh', 999999);
  for (let i = 0; i < 9; i++, w.day++) await w.sync(p);
  w.day--;
  assert.deepEqual([(await w.sync(p)).world.stars, (await w.row(p)).stars], [mostStars(w.day), mostStars(w.day)]);
  for (const stars of [-5, 3.5, '90', null, 1e9]) assert.equal((await w.sync(w.person('x', 'bh', stars))).world.stars, 0);
});

test('stars grow at most by a believable number a day, and nothing honest is lost', async () => {
  const w = new World(), p = w.person('عزيز', 'bh', 250), stars = async (n = p.stars) => (await w.sync(p, { stars: n })).world.stars;
  assert.equal(await stars(), A_DAY, 'a new number starts like anybody else');
  assert.equal(await stars(), A_DAY, 'asking again on the same day brings nothing');
  w.day++;
  assert.equal(await stars(), 2 * A_DAY);
  w.day++;
  assert.equal(await stars(), 250);
  // friends see what the phone says
  assert.equal((await w.row(p)).stars, 250);
  // two phones: the older one takes nothing away for good
  assert.equal(await stars(40), 40);
  assert.equal(await stars(), 250);
  // after a holiday without internet up to three days together
  const q = w.person('بدر', 'bh', 5);
  await w.sync(q);
  w.day += 30;
  q.stars = 300;
  assert.equal((await w.sync(q)).world.stars, 5 + 3 * A_DAY);
});

// ---- the week ----

test('the match counts new stars of this week, the best twenty of each side', async () => {
  // those with the fewest stars win the most new ones
  const w = new World(), bh = await w.team('bh', 22, (i) => 100 - 2 * i), sa = await w.team('sa', 20, 60);
  w.later();
  let { match } = (await w.sync(bh[0])).world;
  assert.deepEqual([match.a, match.b, match.x, match.y, match.days, match.best.map((s) => s.length)], ['bh', 'sa', 0, 0, 7, [3, 3]]);
  w.day += 2;
  for (const [i, p] of bh.entries()) { p.stars += i; await w.sync(p); }
  for (const p of sa.slice(0, 10)) { p.stars += 15; await w.sync(p); }
  w.later();
  ({ match } = (await w.sync(sa[0])).world);
  // 21 + 20 + … + 2 are 230, and ten times 15 are 150
  assert.deepEqual([match.a, match.b, match.x, match.y, match.days], ['sa', 'bh', 8, 12, 5]);
  assert.deepEqual(match.best.map((s) => s.map((r) => r.stars)), [[15, 15, 15], [21, 20, 19]]);
  assert.deepEqual([match.best[1][0].name, match.best[1][0].land], ['bh 21', 'bh']);
  // Sunday: a new week begins at zero, at once and not after ten minutes
  w.day = SUNDAY + 6;
  w.at = 12 * 60 * MINUTE - 4 * MINUTE;
  assert.deepEqual([(await w.look('bh')).world.match.x, (await w.look('bh')).world.match.days], [12, 1]);
  w.at += 5 * MINUTE;
  assert.deepEqual([(await w.look('bh')).world.match.x, (await w.look('bh')).world.match.days], [0, 7]);
  w.day = SUNDAY + 7;
  w.at = 0;
  bh[21].stars += 6;
  await w.sync(bh[21]);
  w.later();
  ({ match } = (await w.look('bh')).world);
  assert.deepEqual([match.x, match.best[0].map((r) => r.stars), match.days], [0, [6, 0, 0], 7]);
});

test('old stars are no new ones: a first visit, another country, starting the game again', async () => {
  const w = new World(), fresh = async (p) => { const r = await w.row(p); return r.week === weekOf(w.day) ? Math.max(0, Math.min(r.stars, r.top) - r.base) : 0; };
  const p = w.person('عزيز', 'bh', 200);
  await w.sync(p);
  assert.equal(await fresh(p), 0, 'he brings them along');
  w.day += 2;
  await w.sync(p);
  assert.equal(await fresh(p), 0, 'also while they are still being believed');
  p.stars = 212;
  await w.sync(p);
  assert.equal(await fresh(p), 12);
  // he starts again and wins the same stars once more
  for (const s of [0, 90, 212]) await w.sync(p, { stars: s });
  assert.equal(await fresh(p), 12);
  w.day = SUNDAY + 37;
  await w.sync(p, { stars: 220 });
  assert.equal(await fresh(p), 8);
  await w.sync(p, { stars: 220, land: 'sa' });
  assert.deepEqual([(await w.row(p)).land, await fresh(p)], ['sa', 0]);
  await w.sync(p, { stars: 223, land: 'sa' });
  assert.equal(await fresh(p), 3);
});

const letters = (n) => [...'abcdefghijklmnopqrstuvwxyz'].slice(0, n);
/** Plays [weeks] weeks and hands every week's pairs to [look]. */
function season(lands, weeks, look) {
  let met = [];
  for (let week = 1; week <= weeks; week++) {
    const pairs = draw(lands, week, met);
    assert.deepEqual(draw([...lands], week, [...met]), pairs, 'always the same');
    assert.equal(new Set(pairs.flat()).size, 2 * Math.floor(lands.length / 2), 'everybody once, one is left with an odd number');
    look(pairs, week);
    met = [...met.filter((m) => m.week > week - 3), ...pairs.flatMap(([a, b]) => [{ week, land: a, foe: b }, { week, land: b, foe: a }])];
  }
}

test('pairs: neighbours, never twice in a row when there are others, and nobody rests twice in a row', () => {
  assert.deepEqual([draw([], 1, []), draw(['a'], 1, []), draw(['a', 'b'], 1, [])], [[], [], [['a', 'b']]]);
  assert.deepEqual(draw(letters(6), 1, []), [['a', 'b'], ['c', 'd'], ['e', 'f']]);
  season(['a', 'b'], 4, (pairs) => assert.deepEqual(pairs, [['a', 'b']]));
  for (const n of [3, 4, 5, 6, 7, 12, 13, 22]) {
    const lands = letters(n);
    let last = new Set(), rested = null, far = 0;
    season(lands, 12, (pairs, week) => {
      const now = new Set(pairs.map((p) => [...p].sort().join())), rest = lands.find((l) => !pairs.flat().includes(l)) ?? null;
      for (const p of now) assert.ok(!last.has(p), `${n} countries, week ${week}: ${p} again`);
      assert.ok(rest === null || rest !== rested, `${n} countries, week ${week}: ${rest} rests again`);
      far += pairs.reduce((sum, [a, b]) => sum + Math.abs(lands.indexOf(a) - lands.indexOf(b)), 0) / pairs.length / 12;
      [last, rested] = [now, rest];
    });
    assert.ok(far <= 2.5, `${n} countries: ${far} places apart`);
  }
});

test('a match is written down once and holds all week, and who becomes big enough gets one too', async () => {
  const w = new World(), teams = {};
  for (const [i, l] of ['sa', 'bh', 'kw', 'qa', 'om'].entries()) teams[l] = await w.team(l, l === 'om' ? 19 : 20, 80 - 10 * i);
  const foes = async () => { w.later(); const out = {}; for (const l of Object.keys(teams)) out[l] = (await w.look(l)).world.match?.b ?? null; return out; };
  assert.deepEqual(await foes(), { sa: 'bh', bh: 'sa', kw: 'qa', qa: 'kw', om: null });
  // Qatar becomes the best: this week nothing changes
  w.day += 3;
  for (const p of teams.qa) { p.stars += 80; await w.sync(p); }
  assert.deepEqual(await foes(), { sa: 'bh', bh: 'sa', kw: 'qa', qa: 'kw', om: null });
  await w.sync(w.person('om', 'om', 10));
  assert.equal((await foes()).om, null, 'an odd one waits');
  teams.eg = await w.team('eg', 20, 30);
  assert.deepEqual(await foes(), { sa: 'bh', bh: 'sa', kw: 'qa', qa: 'kw', om: 'eg', eg: 'om' });
  const weeks = [await foes()];
  for (let i = 0; i < 4; i++) { w.day += 7; weeks.push(await foes()); }
  for (let i = 1; i < 5; i++) for (const l of Object.keys(teams)) assert.notEqual(weeks[i][l], weeks[i - 1][l], `week ${i}, ${l}`);
  for (const f of weeks) for (const l of Object.keys(teams)) assert.equal(f[f[l]], l, 'both ways round');
});

// ---- names ----

test('three reports hide a name until the owner has looked', async () => {
  const w = new World(), bad = (await w.team('bh', 1, 90, 'اسم'))[0], people = await w.team('bh', 5, 30), n = async () => (await w.all('SELECT * FROM reports')).length;
  const seen = async (p) => (await w.sync(p)).world.mine.top.find((r) => r.id === bad.id).name;
  w.later();
  assert.deepEqual([(await w.report(people[0], bad)).ok, await n()], [true, 1]);
  await w.report(people[0], bad);
  assert.equal(await n(), 1, 'one for each reporter');
  await w.report(people[1], bad);
  assert.equal(await seen(people[0]), 'اسم 0');
  await w.report(people[2], bad);
  assert.deepEqual([await seen(people[0]), await seen(bad)], ['', 'اسم 0'], 'at once, but he himself still sees it');
  assert.equal((await w.sync(people[0])).world.mine.next.name, '');
  for (const l of Object.values((await w.sync(people[0])).world.far)) assert.equal(l.top.find((r) => r.id === bad.id).name, '', 'the lists of the road too');
  // friends do not see it either
  const me = (p) => ({ rules: 1, day: w.day, name: 'ربع', me: { name: p.name, stars: p.stars, land: 'bh' } });
  const code = (await w.ask(bad, '/v1/groups', me(bad))).groups[0].code;
  assert.equal((await w.ask(null, `/v1/groups/${code}`)).owner, '');
  assert.equal((await w.ask(people[0], `/v1/groups/${code}/join`, me(people[0]))).groups[0].members.find((m) => m.id === bad.id).name, '');
  // another name does not help
  bad.name = 'اسم آخر';
  await w.sync(bad);
  w.later();
  assert.equal(await seen(people[0]), '');

  const waits = await w.all(list);
  assert.deepEqual([waits.length, waits[0].id, waits[0].name_now, waits[0].reported, waits[0].reports], [1, bad.id, 'اسم آخر', 'اسم 0', 3]);
  // the owner takes it away: this name is gone, another one is seen again
  for (const q of decide('away', bad.id).split(';')) await w.raw.prepare(q).run();
  await w.sync(bad);
  w.later();
  assert.equal(await seen(people[0]), '');
  bad.name = 'بدر';
  await w.sync(bad);
  w.later();
  assert.equal(await seen(people[0]), 'بدر');
  // or he keeps it: then no report hides it any more
  for (const p of people.slice(0, 3)) await w.report(p, bad);
  assert.equal(await seen(people[0]), '');
  for (const q of decide('fine', bad.id).split(';')) await w.raw.prepare(q).run();
  for (const p of people) await w.report(p, bad);
  w.later();
  assert.deepEqual([await seen(people[0]), await n()], ['بدر', 0]);
});

test('reports that are none', async () => {
  const w = new World(), [a, b] = await w.team('bh', 2, 20);
  assert.equal((await w.report(w.person('nobody'), a)).status, 403, 'who has never been here');
  assert.equal((await w.report(a, a)).status, 404);
  assert.equal((await w.report(a, { id: 'zzz' })).status, 404);
  assert.equal((await w.report(a, b, 'face')).status, 400);
  assert.equal((await w.ask(null, '/v1/report', { who: a.id, why: 'name' })).status, 401);
});

test('the word filter: strangers see nothing, friends the name', async () => {
  const w = new World(), p = (await w.team('bh', 1, 50, 'fuck'))[0], q = (await w.team('bh', 1, 20, 'بدر'))[0];
  w.later();
  const r = (await w.sync(q)).world;
  assert.deepEqual([r.mine.top[0].name, r.mine.next.name, (await w.sync(p)).world.mine.top[0].name], ['', '', 'fuck 0']);
  const me = (x) => ({ rules: 1, day: w.day, name: 'ربع', me: { name: x.name, land: 'bh' } }), code = (await w.ask(p, '/v1/groups', me(p))).groups[0].code;
  assert.equal((await w.ask(q, `/v1/groups/${code}/join`, me(q))).groups[0].members.find((m) => m.id === p.id).name, 'fuck 0');

  for (const n of ['شرموطة', 'ش ر م و ط', 'شر موطة', 'شـرمـوطـه', 'قحبه', 'گحبة', 'ق.ح.ب.ة', 'قحب٥', 'ككككس', 'كس أمك', 'يا كلب', 'ولد الكلب', 'ابن كلب', 'ط1ز', 'طيييز', 'منيوچ', 'ز ب', 'الزب', 'حمااار',
    'f.u.c.k', 'FUUUCK', 'fuck you', 'xXfuckXx', 'sh1t', '5h1t', 'a$$', 'b1tch', 'p0rn', 'n1gga', 's3x', 'ｆｕｃｋ', 'fück', 'k7ba', '9a7ba', 'sharmouta', 'kos omak']) assert.ok(rude(n), n);
});

test('normal names are not touched', () => {
  const names = ['محمد', 'أحمد', 'عبدالله', 'عبدالعزيز', 'عبدالرحمن', 'خالد', 'سعود', 'فيصل', 'فهد', 'سلطان', 'ناصر', 'تركي', 'بندر', 'نايف', 'منيف', 'زبير', 'الزبير', 'زبيدة', 'كساب', 'كسرى', 'عكاشة', 'طارق', 'ماهر', 'طاهر', 'عاهد',
    'جاسم', 'قاسم', 'راشد', 'حمد', 'حمران', 'حمود', 'عيسى', 'يعقوب', 'إسحاق', 'لوط', 'خولة', 'خولان', 'فرج', 'فرح', 'شاذلي', 'نرجس', 'رانية', 'غازي', 'عرسان', 'كلثوم', 'كليب', 'الكلباني', 'الكلبي', 'الحسني', 'بو كسار', 'دنيا كريم', 'أبا حيدر', 'بنت ناكر',
    'مريم', 'فاطمة', 'نورة', 'لولوة', 'شيخة', 'العنود', 'هيا', 'نيكول', 'دومينيك', 'كسكس', 'رباحي', 'عايض', 'ديمة', 'غبيش', 'وسيم', 'قذافي', 'خليفة',
    'Mohammed', 'Hassan', 'Hussain', 'Nasser', 'Abdulbaset', 'Faisal', 'Khalifa', 'Khawla', 'Khawaldeh', 'Zeinab', 'Zubair', 'Kassim', 'Dana', 'Fahad', 'Essex', 'Harshit', 'Kalbani', 'Aziz 7', 'Ali 55', 'A55', '7175', '8008', 'M S', 'Player', ''];
  assert.deepEqual(names.filter(rude), []);
  assert.ok(names.length > 60);
});

// ---- leaving, and signing in ----

test('deleting takes him out of the finished lists, the reports and the match', async () => {
  const w = new World(), bh = await w.team('bh', 21, (i) => 50 + i, 'لاعب'), sa = await w.team('sa', 20, 60), him = bh[20];
  him.stars += 20;
  await w.sync(him);
  w.later();
  assert.equal((await w.look('sa')).world.match.best[1][0].id, him.id);
  await w.report(him, sa[0]);
  await w.report(sa[0], him);
  assert.equal((await w.ask(him, '/v1/delete', {})).gone, true);
  assert.equal((await w.all('SELECT * FROM reports')).length, 0);
  assert.equal(await w.row(him), null);
  const stored = (await w.all('SELECT body FROM boards')).map((b) => b.body).join();
  assert.ok(!stored.includes(him.id) && !stored.includes(`"${him.name}"`), 'at once, not with the next count');
  w.later();
  assert.equal((await w.look('bh')).world.mine.count, 20);
  // the last one of a country takes its list along
  const only = w.person('وحيد', 'om', 5);
  await w.sync(only);
  w.later();
  await w.look('om');
  await w.ask(only, '/v1/delete', {});
  w.later();
  await w.look('om');
  assert.deepEqual((await w.all('SELECT name FROM boards ORDER BY name')).map((b) => b.name), ['all', 'bh', 'sa']);
});

test('signing in takes country, stars and reports along', async () => {
  const pair = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) }, true, ['sign', 'verify']);
  const jwk = { ...await crypto.subtle.exportKey('jwk', pair.publicKey), kid: 'k1' }, b64 = (x) => Buffer.from(JSON.stringify(x)).toString('base64url');
  const w = new World({ WORLD: 'on', GOOGLE_IDS: 'web.apps', keys: async () => ({ keys: [jwk] }) });
  const login = async (p, sub) => {
    const body = `${b64({ alg: 'RS256', kid: 'k1' })}.${b64({ iss: 'https://accounts.google.com', aud: 'web.apps', sub, exp: noon(w.day) / 1000 + 600 })}`;
    const token = `${body}.${Buffer.from(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', pair.privateKey, Buffer.from(body))).toString('base64url')}`;
    const r = await w.ask(p, '/v1/login', { rules: 1, kind: 'g', token, day: w.day, me: { name: p.name, stars: p.stars, land: p.land } });
    p.id = r.player ?? p.id;
    return r;
  };
  const others = await w.team('bh', 3, 10);
  // the first phone has no country yet
  const a = w.person('عزيز', '', 0);
  await login(a, '7');
  const b = w.person('عزيز', 'bh', 60), old = b.id;
  await w.sync(b);
  b.stars = 75;
  await w.sync(b);
  // too new for a report that counts: this one is from a time when that was no question
  await w.raw.prepare('INSERT INTO reports (who, reporter, name, day) VALUES (?, ?, ?, ?)').bind(others[0].id, b.id, others[0].name, w.day).run();
  for (const p of others) await w.report(p, b);
  await login(b, '7');
  assert.equal(b.id, a.id);
  let r = await w.row(a);
  assert.deepEqual([r.land, r.top, r.base, r.hide], ['bh', 75, 60, 2], 'the reported name stays hidden');
  assert.equal(await w.row({ id: old }), null);
  assert.deepEqual((await w.all('SELECT who, reporter FROM reports ORDER BY who')).map((x) => [x.who, x.reporter]).sort(), [[others[0].id, a.id], ...others.map((p) => [a.id, p.id])].sort());
  assert.ok(!(await w.all('SELECT body FROM boards')).some((x) => x.body.includes(old)));
  // both have a country: the one of his account stays, and no new stars come out of it
  const c = w.person('عزيز', 'sa', 85);
  await w.sync(c);
  await login(c, '7');
  r = await w.row(a);
  assert.deepEqual([r.land, r.top, r.base], ['bh', 85, 85]);
});

// ---- what it costs ----

test('a request reads two stored lists, writes nothing new, and only one request counts', async () => {
  const w = new World(), [p] = await w.team('bh', 30, (i) => 20 + i);
  await w.team('sa', 30, 40);
  w.later();
  await w.look();
  w.asked = [];
  await w.sync(p);
  assert.equal(w.asked.filter((q) => /^\s*(INSERT|UPDATE|DELETE)/.test(q)).length, 0);
  assert.deepEqual(w.asked.length, 3, 'who he is, his groups, the stored lists');
  // thirty at the same moment: one of them counts
  w.later();
  w.asked = [];
  await Promise.all(Array.from({ length: 30 }, () => w.look('bh')));
  assert.equal(w.asked.filter((q) => q.includes('AS steps')).length, 2);
  // with many players the lists hold longer (READS in world.js)
  await w.raw.prepare("UPDATE boards SET wait = 0 WHERE name = 'all'").run();
  w.later();
  await w.look();
  assert.equal((await w.all("SELECT wait FROM boards WHERE name = 'all'"))[0].wait, 10 * MINUTE);
});

test('when counting fails the old lists are still there', async () => {
  const w = new World(), [p] = await w.team('bh', 2, 30), log = console.error;
  w.later();
  const batch = w.db.batch, said = [];
  w.db.batch = async () => { throw new Error('too busy'); };
  console.error = (e) => said.push(e.message);
  const r = await w.look('bh');
  console.error = log;
  w.db.batch = batch;
  assert.deepEqual([r.status, r.world.all.count > 0, said], [200, true, ['too busy']]);
  assert.equal((await w.sync(p)).status, 200);
});

test('the test players never go to a real server', () => {
  for (const address of ['https://example.com', 'http://localhost.example.com:8787', 'https://localhost:8787']) {
    assert.throws(() => execFileSync(process.execPath, [fileURLToPath(new URL('./crowd.js', import.meta.url)), address], { stdio: 'pipe' }), /Only for the server on this computer/);
  }
});
