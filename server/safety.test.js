// What somebody could do to the server with a small program, and what it does about it.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { gzipSync } from 'node:zlib';
import { copies, copy, daily, restore } from './backup.mjs';
import { openD1 } from './d1.js';
import { counters, LISTS, may, netOf } from './limits.js';
import { handle, sweep } from './lists.js';
import { sha256 } from './login.js';
import { decide, list } from './names.js';

const DAY = 86400000, MINUTE = 60000, SUNDAY = 20842;
const rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, pair = await crypto.subtle.generateKey({ ...rsa, modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) }, true, ['sign', 'verify']);
const jwk = { ...await crypto.subtle.exportKey('jwk', pair.publicKey), kid: 'k1' }, b64 = (x) => Buffer.from(JSON.stringify(x)).toString('base64url');

class World {
  constructor() {
    Object.assign(this, { day: SUNDAY, at: 0, n: 0, db: openD1() });
    this.env = { WORLD: 'on', APPLE_IDS: 'app', GOOGLE_IDS: 'web', keys: async () => ({ keys: [jwk] }), ...counters(LISTS, () => this.now) };
  }
  get now() { return this.day * DAY + 9 * 3600000 + this.at; }
  person(name = '', stars = 0, ip = '1.2.3.4') { const n = ++this.n; return { name, stars, ip, id: `p${String(n).padStart(11, '0')}`, key: String(n).padStart(4, '0').repeat(6) }; }
  async ask(p, path, body, more = {}) {
    const headers = { ...(p.id ? { authorization: `Bearer ${p.id}.${p.key}` } : {}), ...(p.ip ? { 'cf-connecting-ip': p.ip } : {}), ...more.headers };
    const r = await handle(new Request(`http://x${path}`, { method: body ? 'POST' : 'GET', headers, body: body && (more.raw ? body : JSON.stringify(body)), duplex: 'half' }), this.db, this.now, this.env);
    return { status: r.status, wait: r.headers.get('retry-after'), ...(await r.json()) };
  }
  sync(p, more) { return this.ask(p, '/v1/sync', { rules: 1, day: this.day, me: { name: p.name, stars: p.stars, land: 'bh' }, ...more }); }
  report(by, who) { return this.ask(by, '/v1/report', { who: who.id, why: 'name' }); }
  async letter(kind, sub, nonce) {
    const body = `${b64({ alg: 'RS256', kid: 'k1' })}.${b64({ iss: kind === 'a' ? 'https://appleid.apple.com' : 'https://accounts.google.com', aud: kind === 'a' ? 'app' : 'web', sub, exp: this.now / 1000 + 600, ...(nonce === undefined ? {} : { nonce }) })}`;
    return `${body}.${Buffer.from(await crypto.subtle.sign(rsa, pair.privateKey, Buffer.from(body))).toString('base64url')}`;
  }
  async login(p, sub = 'me') {
    const nonce = 'n'.repeat(32), r = await this.ask(p, '/v1/login', { rules: 1, kind: 'a', nonce, token: await this.letter('a', sub, await sha256(nonce)), me: { name: p.name } });
    if (r.status === 200) p.id = r.player;
    return r;
  }
  async all(sql, ...values) { return (await this.db.prepare(sql).bind(...values).all()).results; }
  async count(table) { return (await this.all(`SELECT COUNT(*) AS n FROM ${table}`))[0].n; }
}

// ---- how often ----

test('a program that makes players is stopped, and his neighbours play on', async () => {
  const w = new World(), old = w.person('عزيز', 12);
  await w.sync(old);
  w.at += MINUTE;
  let made = 0, last;
  for (let i = 0; i < 100; i++) if ((last = await w.sync(w.person(`x${i}`))).status === 200) made++;
  assert.deepEqual([made, last.status, last.error, last.wait, await w.count('players')], [20, 429, 'busy', '60', 21]);
  // whom the server knows does not notice it, not even behind the same address
  assert.equal((await w.sync(old)).status, 200);
  assert.equal((await w.sync(w.person('بدر', 3, '5.6.7.8'))).status, 200, 'another address');
  // a minute later it goes on: the phone sends the same again
  w.at += MINUTE;
  assert.equal((await w.sync(w.person('مريم', 3))).status, 200);
});

test('new players are counted once for all copies of the server', async () => {
  const w = new World(), got = [], fresh = () => Object.assign(w.env, counters(LISTS, () => w.now));
  for (let i = 0; i < 60; i++) { fresh(); got.push((await w.sync(w.person(`x${i}`))).status); }
  assert.deepEqual([got.filter((s) => s === 200).length, got.at(-1), await w.count('players')], [20, 429, 20]);
  fresh();
  assert.equal((await w.sync(w.person('بدر', 3, '5.6.7.8'))).status, 200, 'another address');
  // no address is written down, and what is there is gone with the next minute
  const doors = await w.all('SELECT * FROM doors ORDER BY n');
  assert.deepEqual([doors.map((d) => d.n), doors.every((d) => d.door >= 0 && d.door < 65536)], [[1, 60], true]);
  w.at += MINUTE;
  assert.equal((await w.sync(w.person('مريم', 3))).status, 200);
  assert.deepEqual((await w.all('SELECT n FROM doors')).map((d) => d.n), [1]);
  // a database without the table lets everybody in
  await w.db.prepare('DROP TABLE doors').run();
  assert.equal((await w.sync(w.person('سالم', 3))).status, 200);
});

test('one phone, and one address, have a limit of their own', async () => {
  const w = new World(), a = w.person('عزيز', 12), b = w.person('بدر', 12);
  for (const p of [a, b]) await w.sync(p);
  w.at += MINUTE;
  const got = [];
  for (let i = 0; i < 45; i++) got.push((await w.sync(a)).status);
  assert.deepEqual([got.filter((s) => s === 200).length, got.at(-1), (await w.sync(b)).status], [40, 429, 200]);
  // with a wrong secret nobody uses up the turns of somebody else
  w.at += MINUTE;
  for (let i = 0; i < 45; i++) await w.sync({ ...a, key: 'x'.repeat(24), ip: '9.9.9.9' });
  assert.equal((await w.sync(a)).status, 200);
  // the questions without a name count for the address
  w.at += MINUTE;
  let open = 0;
  for (let i = 0; i < 320; i++) if ((await w.ask({ ip: '7.7.7.7' }, '/v1/world')).status === 200) open++;
  assert.equal(open, 300);
});

test('what he played while the server was busy is not lost', async () => {
  const w = new World(), a = w.person('عزيز', 12), news = { days: [{ day: SUNDAY, points: 900, run: 'A'.repeat(300) }] };
  await w.ask(a, '/v1/groups', { rules: 1, day: w.day, name: 'ربع', me: { name: 'عزيز', stars: 12 } });
  for (let i = 0; i < 45; i++) await w.sync(a);
  assert.equal((await w.sync(a, news)).status, 429);
  assert.equal(await w.count('days'), 0);
  w.at += MINUTE;
  assert.equal((await w.sync(a, news)).groups[0].members[0].today, 900);
});

test('an address of the new kind counts by its first half', () => {
  assert.deepEqual(['2a02:cb80:1:2:3:4:5:6', '2A02:CB80:0001:2::9', '2a02:cb80::1', '::1', '1.2.3.4', null].map(netOf), ['2a02:cb80:1:2', '2a02:cb80:1:2', '2a02:cb80:0:0', '0:0:0:0', '1.2.3.4', '']);
});

test('the program that Cloudflare starts counts, and it does not fill its memory', async () => {
  const w = new World(), p = w.person('عزيز'), got = [], { default: worker } = await import('./worker.js');
  for (let i = 0; i < 45; i++) got.push((await worker.fetch(new Request('http://x/v1/save?rev=0', { headers: { authorization: `Bearer ${p.id}.${p.key}`, 'cf-connecting-ip': `1.1.1.${i}` } }), { DB: w.db })).status);
  // a real minute may end in the middle of it
  assert.ok(got.filter((s) => s === 429).length >= 5 || new Date().getSeconds() < 3, got.join());
  const { X } = counters({ X: 1 }, () => 0);
  for (let i = 0; i < 50000; i++) X(`k${i}`);
  assert.deepEqual([X('k49999'), X('new')], [false, true]);
});

test('without counters nobody is stopped', async () => {
  const w = new World(), p = w.person('عزيز');
  assert.deepEqual([may(undefined, 'x'), may(() => false, ''), may(() => false, 'x')], [true, true, false]);
  w.env = {};
  for (let i = 0; i < 60; i++) assert.equal((await w.sync(p)).status, 200);
});

// ---- how much ----

test('a body that is too big is not read to the end', async () => {
  const w = new World(), p = w.person('عزيز');
  await w.sync(p);
  // it says how long it is: nothing is read
  let pulled = 0;
  const big = () => new ReadableStream({ pull(c) { pulled++; c.enqueue(new Uint8Array(10000).fill(97)); if (pulled > 500) c.close(); } }, { highWaterMark: 0 });
  assert.deepEqual([(await w.ask(p, '/v1/sync', big(), { raw: true, headers: { 'content-length': '5000000' } })).status, pulled], [413, 0]);
  // it says nothing, or lies: it is let go at the limit
  for (const headers of [{}, { 'content-length': '10' }]) {
    pulled = 0;
    const r = await w.ask(p, '/v1/sync', big(), { raw: true, headers });
    assert.deepEqual([r.status, r.error, pulled <= 6], [413, 'size', true], `${pulled}`);
  }
  // what was allowed before still is: 16,000 letters, also Arabic ones
  const save = { rules: 1, day: w.day, me: { name: 'عزيز' }, more: 'ع'.repeat(15900) };
  assert.equal((await w.ask(p, '/v1/sync', save)).status, 200);
  assert.equal((await w.ask(p, '/v1/sync', { ...save, more: 'ع'.repeat(16000) })).status, 413);
  for (const raw of ['', 'x', '[]', '5']) assert.equal((await w.ask(p, '/v1/sync', raw || new Uint8Array(0), { raw: true })).status, 400);
});

// ---- hidden names ----

/** Three strangers who were made for it. */
async function gang(w, stars, days) {
  const them = [w.person('أ', stars, '1.1.1.1'), w.person('ب', stars, '1.1.1.2'), w.person('ج', stars, '1.1.1.3')];
  for (const p of them) await w.sync(p);
  w.day += days;
  for (const p of them) await w.sync(p);
  return them;
}
const hide = async (w, p) => (await w.all('SELECT hide FROM players WHERE id = ?', p.id))[0].hide;

test('invented players cannot hide a name', async () => {
  for (const [stars, days, hidden, why] of [[200, 0, 0, 'made today'], [200, 2, 0, 'two days old'], [0, 9, 0, 'never played'], [9, 9, 0, 'hardly played'], [10, 3, 2, 'real players']]) {
    const w = new World(), victim = w.person('عزيز', 40, '8.8.8.8');
    await w.sync(victim);
    for (const p of await gang(w, stars, days)) assert.equal((await w.report(p, victim)).ok, true, 'nobody is told whether he counts');
    assert.equal(await hide(w, victim), hidden, why);
  }
});

test('three who work together hide five names a day at most, and the owner gives them back', async () => {
  const w = new World(), all = [];
  for (let i = 0; i < 8; i++) all.push(w.person(`لاعب ${i}`, 40, `8.8.8.${i}`));
  for (const p of all) await w.sync(p);
  const them = await gang(w, 30, 3);
  for (const v of all) for (const p of them) await w.report(p, v);
  const waiting = async () => (await w.all(list)).filter((r) => r.state === 'waits');
  assert.equal((await waiting()).length, 5);
  // the same one again is no new one
  for (const p of them) assert.equal((await w.report(p, all[0])).ok, true);
  const first = (await waiting()).find((r) => r.id === all[0].id);
  assert.deepEqual([first.name_now, first.reported, first.reports, first.reporters_since.split('; ').length], ['لاعب 0', 'لاعب 0', 3, 3]);
  assert.match(first.reporters_since, /^2027-01-24 with 30 stars; /);
  // he says that it is fine: seen again, and no report hides it any more
  const run = async (sql) => { for (const q of sql.split(';')) await w.db.prepare(q).run(); };
  await run(decide('fine', all[0].id));
  for (const p of them) await w.report(p, all[0]);
  assert.deepEqual([await hide(w, all[0]), (await waiting()).length], [4, 4]);
  await run(decide('away', all[1].id));
  assert.deepEqual([await hide(w, all[1]), (await w.all(list)).filter((r) => r.state === 'away').length], [3, 1]);
  for (const bad of ["x' OR 1=1 --", '', undefined, 'short']) assert.throws(() => decide('fine', bad));
  assert.throws(() => decide('drop', all[0].id));
});

// ---- logins ----

test('a stolen letter of Google is worth nothing, and older builds still get in', async () => {
  const w = new World(), nonce = 'r'.repeat(32), hash = await sha256(nonce), thief = w.person('x', 0, '6.6.6.6');
  const enter = async (p, token, more) => (await w.ask(p, '/v1/login', { rules: 1, kind: 'g', token, me: { name: 'g' }, ...more })).status;
  const good = await w.letter('g', 'me', hash);
  assert.equal(await enter(w.person('عزيز'), good, { nonce }), 200);
  for (const more of [{}, { nonce: '' }, { nonce: null }, { nonce: 'q'.repeat(32) }, { nonce: hash }]) assert.equal(await enter(thief, good, more), 403, JSON.stringify(more));
  // up to build 13: the game sent an empty one. Android's letter then had none, that of the iPhone one that Google made up itself
  for (const [i, inside] of [undefined, 'Zm9vYmFyYmF6cXV4Zm9vYmFyYmF6cXV4Zm9vYmFyYmE'].entries()) {
    const old = await w.letter('g', `old${i}`, inside);
    assert.equal(await enter(w.person('قديم', 0, `3.3.3.${i}`), old, { nonce: '' }), 200);
    assert.equal(await enter(thief, old, { nonce }), 403, 'a game that sends one has to have it in the letter');
  }
});

test('signing out takes the secret of this phone away, and only this one', async () => {
  const w = new World(), first = w.person('عزيز', 5), second = w.person('عزيز', 5), id = first.id;
  await w.login(first);
  await w.ask(first, '/v1/save', { rev: 0, save: '{"gold":5}' });
  await w.login(second);
  assert.equal(second.id, id);
  // who has no login keeps his secret: it is his only way back
  const guest = w.person('ضيف', 5);
  await w.sync(guest);
  assert.deepEqual([(await w.ask(guest, '/v1/logout', {})).error, (await w.sync(guest)).status], ['login', 200]);

  assert.equal((await w.ask(second, '/v1/logout', {})).out, true);
  assert.deepEqual([(await w.sync(second)).status, (await w.sync(second)).error, (await w.sync(first)).status], [401, 'login', 200]);
  // the first phone too, whose secret stands in his row
  assert.equal((await w.ask(first, '/v1/logout', {})).out, true);
  assert.deepEqual([(await w.sync(first)).status, await w.count('players'), await w.count('phones')], [401, 2, 0]);
  // and he comes back with a new secret and finds everything
  const again = w.person();
  assert.deepEqual([(await w.login(again)).save, again.id], ['{"gold":5}', id]);
});

test('a lost phone is thrown out from another one', async () => {
  for (const lost of [0, 1]) {
    const w = new World(), phones = [w.person('عزيز', 5), w.person('عزيز', 5), w.person('عزيز', 5)];
    for (const p of phones) await w.login(p);
    const mine = phones[1 - lost];
    assert.equal((await w.ask(mine, '/v1/logout', { others: true })).out, true);
    for (const p of phones) assert.equal((await w.sync(p)).status, p === mine ? 200 : 401);
    assert.equal((await w.ask(phones[lost], '/v1/save?rev=0')).error, 'login', 'older builds sign themselves out when they hear this');
    assert.equal((await w.ask(phones[lost], '/v1/delete', {})).status, 401, 'who found it cannot delete him');
  }
});

// ---- cleaning up ----

test('only who never had anything is swept away', async () => {
  const w = new World(), run = 'A'.repeat(300), me = (more) => ({ rules: 1, day: w.day, me: { name: 'x', land: 'bh', ...more } });
  const people = Object.fromEntries(['nothing', 'star', 'metre', 'won', 'group', 'day', 'month', 'login', 'reported', 'young'].map((k, i) => [k, w.person(k, 0, `4.4.4.${i}`)]));
  const say = (k, path, body) => w.ask(people[k], path, body);
  await say('nothing', '/v1/sync', me());
  await say('star', '/v1/sync', me({ stars: 1 }));
  await say('metre', '/v1/sync', me({ road: 1 }));
  await say('won', '/v1/sync', me({ wins: 1 }));
  await say('group', '/v1/groups', { ...me(), name: 'ربع' });
  await say('day', '/v1/sync', { ...me(), days: [{ day: w.day, points: 1, run }] });
  await say('month', '/v1/sync', { ...me(), month: { month: 24324, metres: 5 } });
  await w.login(people.login);
  await say('reported', '/v1/sync', me());
  await w.db.prepare("INSERT INTO reports (who, reporter, name, day) VALUES (?, 'somebody', 'x', 1)").bind(people.reported.id).run();
  w.day += 30;
  await sweep(w.db, w.now);
  assert.equal(await w.count('players'), 9, 'a month is not over yet');
  await say('young', '/v1/sync', me());
  w.day += 1;
  await sweep(w.db, w.now);
  const left = (await w.all('SELECT id FROM players')).map((r) => r.id);
  assert.deepEqual(Object.keys(people).filter((k) => !left.includes(people[k].id)), ['nothing']);
  // was he real after all? His phone says who he is, and he is back
  const back = await say('nothing', '/v1/sync', me({ stars: 7 }));
  assert.deepEqual([back.status, back.world.stars], [200, 7]);
});

// ---- the copy on the Mac ----

/** The database as `wrangler d1 export` writes it. */
async function dump(db) {
  const rows = async (sql) => (await db.prepare(sql).all()).results, quote = (v) => (v === null ? 'NULL' : typeof v === 'number' ? v : `'${v.replaceAll("'", "''")}'`);
  let out = 'PRAGMA defer_foreign_keys=TRUE;\n';
  for (const { type, name, sql } of await rows("SELECT type, name, sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY type = 'index'")) {
    out += `${sql};\n`;
    if (type === 'table') for (const r of await rows(`SELECT * FROM ${name}`)) out += `INSERT INTO "${name}" (${Object.keys(r).map((k) => `"${k}"`).join(',')}) VALUES(${Object.values(r).map(quote).join(',')});\n`;
  }
  return out;
}

test('a copy once a week that can be loaded again, and he hears about it when it fails', async () => {
  const w = new World(), a = w.person("ع'زيز", 12), folder = fs.mkdtempSync(path.join(os.tmpdir(), 'rimal-')), at = path.join(folder, 'copies'), said = [];
  await w.login(a);
  await w.ask(a, '/v1/save', { rev: 0, save: '{"name":"it\'s me; \\"x\\""}' });
  const text = await dump(w.db), day = (n) => Date.UTC(2027, 0, 1 + n, 10), asked = [];
  let answer = () => text;
  const ask = (...args) => { asked.push(args.slice(0, 4).join(' ')); fs.writeFileSync(args.at(-1), answer()); }, go = (n) => daily({ folder: at, now: day(n), ask, say: (s) => said.push(s) });
  try {
    const file = go(0);
    assert.deepEqual([path.basename(file), asked, said], ['rimal-lists-2027-01-01.sql.gz', ['d1 export rimal-lists --remote'], []]);
    if (process.platform !== 'win32') assert.deepEqual([fs.statSync(at).mode & 0o777, fs.statSync(file).mode & 0o777], [0o700, 0o600], 'nobody else on this Mac may read it');
    // everything is there again, and the real server can work with it
    const to = path.join(folder, 'again.db');
    assert.equal(restore(file, to).rows.saves, 1);
    assert.equal(await dump(openD1(to)), text);
    assert.throws(() => restore(file, to), /already/);
    // once a week, and the last eight
    assert.deepEqual([go(1), go(6)], ['enough', 'enough']);
    for (let n = 7; n <= 70; n += 7) assert.match(go(n), /2027/);
    assert.deepEqual([copies(at).length, copies(at)[0]], [8, 'rimal-lists-2027-01-22.sql.gz']);
    // without internet: tomorrow again, and after nine days a word
    const last = copies(at).at(-1);
    answer = () => { throw new Error('getaddrinfo ENOTFOUND api.cloudflare.com'); };
    assert.deepEqual([go(77), go(78), said.length, go(79), said.length], ['offline', 'offline', 0, 'failed', 1]);
    // half a file, an empty one, one without players: he hears it, and the good copies stay
    for (const bad of [text.slice(0, text.length / 2), '', text.replace(/INSERT INTO "players".*\n/, '')]) {
      answer = () => bad;
      assert.equal(go(80), 'failed');
    }
    assert.deepEqual([said.length, copies(at).at(-1), fs.readdirSync(at).length], [4, last, 8], 'nothing half made lies around');
    // names that wait for him are said with the copy
    await w.db.prepare('UPDATE players SET hide = 2').run();
    const waits = await dump(w.db);
    answer = () => waits;
    go(81);
    assert.match(said.at(-1), /: 1\./);
    assert.match(copy({ folder: at, now: day(82), ask }).file, /2027-03-24/);
    fs.writeFileSync(path.join(at, 'rimal-lists-2027-04-01.sql.gz'), gzipSync('SELECT nonsense'));
    assert.throws(() => restore(path.join(at, 'rimal-lists-2027-04-01.sql.gz')));
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
});
