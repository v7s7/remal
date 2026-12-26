import test from 'node:test';
import assert from 'node:assert/strict';
import { handle, weekOf, monthOf, medalists, clean, GROUP_SIZE, MAX_GROUPS } from './lists.js';
import { openD1 } from './d1.js';

const DAY = 86400000, run = 'A'.repeat(300);
/** Noon in Bahrain on a day. 20812 is Friday 25 December 2026, its week began on 20807. */
const noon = (day) => day * DAY + 9 * 3600000;

class World {
  constructor() { this.db = openD1(); this.day = 20812; this.n = 0; }
  person(name) { const n = ++this.n; return { name, auth: `Bearer player${String(n).padStart(6, '0')}.${String(n).repeat(22).slice(0, 22)}` }; }
  async ask(who, path, body, at = noon(this.day)) {
    const r = await handle(new Request(`http://x${path}`, { method: body ? 'POST' : 'GET', headers: who ? { authorization: who.auth } : {}, body: body ? JSON.stringify(body) : undefined }), this.db, at);
    return { status: r.status, ...(await r.json()) };
  }
  post(who, path, more = {}, at) { return this.ask(who, path, { rules: 1, day: this.day, me: { name: who.name, hero: 1, outfit: 2, frame: 3, face: 4 }, ...more }, at); }
  play(who, points, day = this.day) { return this.post(who, '/v1/sync', { days: [{ day, points, run }] }); }
  async group(...people) {
    const code = (await this.post(people[0], '/v1/groups', { name: 'ربع الجمعة' })).groups[0].code;
    for (const p of people.slice(1)) await this.post(p, `/v1/groups/${code}/join`);
    return code;
  }
}
const row = (answer, name, g = 0) => answer.groups[g].members.find((m) => m.name === name);

test('weeks begin on Sunday, months are the calendar', () => {
  const day = (y, m, d) => Date.UTC(y, m - 1, d) / DAY;
  assert.equal(weekOf(day(2026, 12, 26)), weekOf(day(2026, 12, 20)));
  assert.equal(weekOf(day(2026, 12, 27)), weekOf(day(2026, 12, 26)) + 1);
  assert.equal(weekOf(day(2026, 12, 20)) * 7 - 4, day(2026, 12, 20));
  assert.equal(monthOf(day(2027, 1, 1)), monthOf(day(2026, 12, 31)) + 1);
});

test('a group: make it, look at it, join it, see each other', async () => {
  const w = new World(), a = w.person('عزيز'), b = w.person('عبود');
  const code = await w.group(a);
  assert.match(code, /^[2-9A-HJKMNP-Z]{6}$/);
  const seen = await w.ask(null, `/v1/groups/${code}`);
  assert.deepEqual([seen.name, seen.owner, seen.count], ['ربع الجمعة', 'عزيز', 1]);
  await w.play(a, 900);
  const l = await w.post(b, `/v1/groups/${code}/join`);
  assert.deepEqual([row(l, 'عزيز').today, row(l, 'عزيز').week, row(l, 'عبود').week], [900, 900, 0]);
  assert.deepEqual([row(l, 'عزيز').hero, row(l, 'عزيز').outfit, row(l, 'عزيز').frame, row(l, 'عزيز').face], [1, 2, 3, 4]);
  // joining twice changes nothing
  assert.equal((await w.post(b, `/v1/groups/${code}/join`)).groups[0].members.length, 2);
  assert.equal((await w.ask(null, '/v1/groups/ZZZZZZ')).status, 404);
});

test('the best try of a day counts, three times at most, and the best five days', async () => {
  const w = new World(), a = w.person('a');
  await w.group(a);
  w.day = 20807;
  await w.play(a, 500);
  await w.play(a, 400);
  assert.equal(row(await w.play(a, 700), 'a').today, 700);
  assert.equal(row(await w.play(a, 800), 'a').today, 800);
  assert.equal(row(await w.play(a, 900), 'a').today, 800, 'a fourth better one is one too many');
  for (const [i, p] of [100, 200, 300, 400, 1000, 50].entries()) {
    w.day = 20808 + i;
    await w.play(a, p);
  }
  const l = row(await w.post(a, '/v1/sync'), 'a');
  assert.deepEqual([l.week, l.played], [800 + 200 + 300 + 400 + 1000, 7]);
  w.day++;
  assert.equal(row(await w.post(a, '/v1/sync'), 'a').week, 0, 'Sunday starts again');
});

test('only open days can be sent', async () => {
  const w = new World(), a = w.person('a');
  await w.group(a);
  for (const day of [w.day + 2, 20806, -1, 1.5, '20812', null]) await w.play(a, 900, day);
  for (const points of [0, -5, 20001, 3.5, '900']) await w.play(a, points);
  await w.post(a, '/v1/sync', { days: [{ day: w.day, points: 900, run: 'no run!' }, null, 7] });
  assert.equal(row(await w.post(a, '/v1/sync'), 'a').week, 0);
  // on Sunday the last day of the old week can still arrive, on Monday not
  const b = w.person('b'), code = await w.group(b);
  w.day = 20814;
  await w.play(b, 640, 20813);
  w.day = 20815;
  await w.play(b, 999, 20813);
  const stored = await w.db.prepare('SELECT points FROM days WHERE day = 20813').first();
  assert.equal(stored.points, 640);
  assert.ok(code);
});

test('medals: given once, a day after the week, and they stay', async () => {
  const w = new World(), people = ['a', 'b', 'c', 'd', 'e'].map((n) => w.person(n));
  await w.group(...people);
  for (const [i, p] of people.slice(0, 4).entries()) await w.play(p, 1000 - i * 100);
  w.day = 20814;
  let l = await w.post(people[0], '/v1/sync');
  assert.deepEqual(row(l, 'a').medals, [0, 0, 0], 'on Sunday somebody may still send');
  w.day = 20815;
  // somebody who comes now has no part in the old week
  const late = w.person('late');
  await w.post(late, `/v1/groups/${l.groups[0].code}/join`);
  for (let i = 0; i < 3; i++) l = await w.post(people[i], '/v1/sync');
  assert.deepEqual(['a', 'b', 'c', 'd', 'e'].map((n) => row(l, n).medals), [[1, 0, 0], [0, 1, 0], [0, 0, 1], [0, 0, 0], [0, 0, 0]]);
  assert.deepEqual(['a', 'b', 'c', 'd'].map((n) => row(l, n).last[0]), [1, 2, 3, 0]);
  // weeks in which nobody opened the game bring nothing, and nothing is lost
  w.day += 30;
  l = await w.post(people[0], '/v1/sync');
  assert.deepEqual([row(l, 'a').medals, row(l, 'a').last], [[1, 0, 0], [0, 0]]);
});

test('a profile: furthest metres, stars, duels won, and the medals of all his groups', async () => {
  const w = new World(), a = w.person('a'), b = w.person('b'), c = w.person('c'), first = await w.group(a, b);
  await w.play(a, 900);
  await w.play(b, 500);
  w.day = 20815;
  await w.group(c, a);
  await w.post(a, '/v1/sync', { me: { name: 'a', hero: 1, outfit: 2, frame: 3, road: 1240, stars: 36, wins: -4 } });
  let l = await w.post(c, '/v1/sync');
  assert.deepEqual([row(l, 'a').road, row(l, 'a').stars, row(l, 'a').wins], [1240, 36, 0]);
  assert.deepEqual([row(l, 'a').medals, row(l, 'a').last], [[1, 0, 0], [0, 0]], 'won in the other group');
  // the group is gone, the medal stays his
  await w.post(b, `/v1/groups/${first}/leave`);
  await w.post(a, `/v1/groups/${first}/leave`);
  l = await w.post(c, '/v1/sync');
  assert.deepEqual(row(l, 'a').medals, [1, 0, 0]);
});

test('no medal without somebody behind you; equal points share a place', () => {
  const m = (...s) => medalists(s.map((score, i) => ({ player: i, score }))).map((p) => `${p.player}:${p.place}`);
  assert.deepEqual(m(500), []);
  assert.deepEqual(m(500, 0), []);
  assert.deepEqual(m(500, 400), ['0:1']);
  assert.deepEqual(m(400, 500, 300), ['0:2', '1:1']);
  assert.deepEqual(m(5, 5), ['0:1', '1:1']);
  assert.deepEqual(m(9, 8, 8, 7, 6), ['0:1', '1:2', '2:2']);
});

test('the month of the Endless Road', async () => {
  const w = new World(), a = w.person('a'), b = w.person('b');
  await w.group(a, b);
  const go = (p, metres, month = monthOf(w.day)) => w.post(p, '/v1/sync', { month: { month, metres } });
  await go(a, 700);
  await go(a, 300);
  await go(b, 650);
  await go(b, 5000, monthOf(w.day) - 1);
  let l = await go(b, 640);
  assert.deepEqual([row(l, 'a').metres, row(l, 'b').metres], [700, 650]);
  // the first of January: the old month still counts, and the list is new
  w.day = 20819;
  l = await go(b, 800, monthOf(20818));
  assert.deepEqual([row(l, 'a').metres, row(l, 'b').metres], [0, 0]);
  w.day = 20820;
  l = await w.post(a, '/v1/sync');
  assert.deepEqual([row(l, 'b').medals, row(l, 'b').last], [[1, 0, 0], [0, 1]]);
});

test('a phone west or east of here sees its own day', async () => {
  const w = new World(), a = w.person('a');
  await w.group(a);
  await w.play(a, 300);
  assert.equal(row(await w.post(a, '/v1/sync', { day: w.day + 1 }), 'a').today, 0);
  assert.equal(row(await w.post(a, '/v1/sync', { day: w.day + 9 }), 'a').today, 0);
  assert.equal(row(await w.post(a, '/v1/sync'), 'a').today, 300);
});

test('only friends see a run, and only with the right key', async () => {
  const w = new World(), a = w.person('a'), b = w.person('b'), stranger = w.person('x');
  await w.group(a, b);
  await w.play(a, 700);
  await w.group(stranger);
  const path = '/v1/run?player=player000001&day=20812';
  assert.deepEqual([(await w.ask(b, path)).run, (await w.ask(b, path)).points], [run, 700]);
  assert.equal((await w.ask(stranger, path)).status, 404);
  assert.equal((await w.ask(null, path)).status, 401);
  const thief = { name: 'a', auth: a.auth.slice(0, -1) + '9' };
  assert.equal((await w.play(thief, 9999)).status, 401);
  assert.equal(row(await w.post(b, '/v1/sync'), 'a').today, 700);
  const stored = await w.db.prepare('SELECT key FROM players').first();
  assert.ok(!a.auth.includes(stored.key), 'the secret itself is not kept');
});

test('leaving, taking somebody out, and forgetting everything', async () => {
  const w = new World(), a = w.person('a'), b = w.person('b'), c = w.person('c'), code = await w.group(a, b, c);
  assert.equal((await w.post(b, `/v1/groups/${code}/remove`, { player: 'player000003' })).status, 403, 'only the owner');
  assert.equal((await w.post(a, `/v1/groups/${code}/remove`, { player: 'player000003' })).groups[0].members.length, 2);
  assert.equal((await w.post(a, `/v1/groups/${code}/leave`)).groups.length, 0);
  assert.equal((await w.post(b, '/v1/sync')).groups[0].owner, 'player000002', 'the next one takes over');
  await w.play(b, 500);
  assert.equal((await w.post(b, '/v1/delete')).gone, true);
  for (const t of ['groups', 'members', 'days', 'months', 'medals']) assert.equal((await w.db.prepare(`SELECT COUNT(*) AS n FROM ${t}`).first()).n, 0, t);
  assert.equal(await w.db.prepare("SELECT 1 AS n FROM players WHERE name = 'b'").first(), null);
});

test('limits: people in a group, groups of a person, size, old games', async () => {
  const w = new World(), a = w.person('a'), code = await w.group(a);
  for (let i = 1; i < GROUP_SIZE; i++) await w.post(w.person(`p${i}`), `/v1/groups/${code}/join`);
  assert.equal((await w.post(w.person('full'), `/v1/groups/${code}/join`)).error, 'full');
  for (let i = 1; i < MAX_GROUPS; i++) await w.post(a, '/v1/groups', { name: `${i}` });
  assert.equal((await w.post(a, '/v1/groups', { name: 'six' })).error, 'groups');
  assert.equal((await w.post(a, '/v1/sync', { x: 'x'.repeat(20000) })).status, 413);
  assert.equal((await w.post(a, '/v1/sync', { rules: 0 })).error, 'old');
  assert.equal((await w.ask(a, '/v1/nothing')).status, 404);
  assert.equal((await w.post(a, '/v1/nothing')).status, 404);
});

test('names are cleaned, in Arabic too', () => {
  assert.equal(clean('  عبدالرحمن بن خالد  ', 12), 'عبدالرحمن بن');
  assert.equal(clean('<b>\u202eAli\n', 12), 'b Ali');
  assert.equal(clean(null, 12), '');
});

test('Cloudflare takes only functions from the file it starts', async () => {
  const worker = await import('./worker.js');
  assert.deepEqual(Object.keys(worker), ['default']);
  const w = new World(), r = await worker.default.fetch(new Request('http://x/v1/groups/ZZZZZZ'), { DB: w.db });
  assert.equal(r.status, 404);
});

test('a page of another address may ask', async () => {
  const r = await handle(new Request('http://x/v1/sync', { method: 'OPTIONS' }), null, 0);
  assert.deepEqual([r.status, r.headers.get('access-control-allow-origin')], [204, '*']);
});
