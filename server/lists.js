// The friends' lists: groups, weeks, months and medals. `worker.js` runs this on
// Cloudflare, `dev.js` on this computer. The rules are written down in
// docs/online.md.
import { may, netOf, newcomer } from './limits.js';
import { admin, count, moveAdmin, settings } from './live.js';
import { sha256, tellApple, whoIs } from './login.js';
import { forgetWorld, hidden, isOn, look, report, rowOf, standing, together, world } from './world.js';

/** Runs of an older `duelRules` (lib/core/duel.dart) went another road. */
export const RULES = 1;
export const GROUP_SIZE = 30, MAX_GROUPS = 5, TRIES = 3, COUNTED_DAYS = 5;

const DAY = 86400000, ZONE = 3 * 3600000;

/** The same numbers as in lib/core/ladder.dart. A week begins on Sunday. */
export const weekOf = (day) => Math.floor((day + 4) / 7);
export const monthOf = (day) => { const d = new Date(day * DAY); return d.getUTCFullYear() * 12 + d.getUTCMonth(); };

class Refused extends Error {
  constructor(status, why) { super(why); this.status = status; }
}
export const refuse = (status, why) => { throw new Refused(status, why); };

const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Max-Age': '86400',
  'Cache-Control': 'no-store',
  'Content-Type': 'application/json; charset=utf-8',
};
const answer = (body, status = 200, more) => new Response(JSON.stringify(body), { status, headers: { ...headers, ...more } });

/** Too often. His phone keeps what it has and asks again later. */
const busy = () => refuse(429, 'busy');

/** [env]: the settings of the server, for logins (login.js) and limits (limits.js). Without them nobody can sign in, and
 *  nobody is counted. */
export async function handle(request, db, now, env = {}) {
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
  const today = Math.floor((now + ZONE) / DAY), url = new URL(request.url), net = netOf(request.headers.get('cf-connecting-ip'));
  try {
    if (!may(env.DOOR, net)) busy();
    // the lists of strangers, for who has no country yet: the same for everybody, so a phone may keep them for a minute
    if (url.pathname === '/v1/world' && request.method === 'GET') {
      return answer({ day: today, world: isOn(env) ? await look(db, url.searchParams.get('land'), today, now) : null }, 200, { 'Cache-Control': 'public, max-age=60' });
    }
    // how the owner has set the game, for every phone
    if (url.pathname === '/v1/now' && request.method === 'GET') {
      const [{ set, every }] = await Promise.all([settings(db, now, today), count(db, url.searchParams, today)]);
      return answer({ day: today, now: set, every });
    }
    return answer(await route(request, url, db, today, env, now, net));
  } catch (e) {
    if (e instanceof Refused) return answer({ error: e.message }, e.status, e.status === 429 ? { 'Retry-After': '60' } : {});
    console.error(e);
    return answer({ error: 'server' }, 500);
  }
}

async function route(request, url, db, today, env, now, net) {
  const path = url.pathname, post = request.method === 'POST', on = isOn(env);
  const group = /^\/v1\/groups\/([2-9A-HJKMNP-Z]{6})(?:\/(join|leave|remove))?$/.exec(path);
  // the one question a phone may ask before it has joined: whose list is this?
  if (group && !group[2] && !post) return peek(db, group[1], on);

  const me = await player(request, db, env);
  if (!me.row && !may(env.NEW, net)) busy();
  if (path === '/v1/run' && !post) return run(db, me, url.searchParams);
  if (path === '/v1/save' && !post) return saved(db, me, whole(+url.searchParams.get('rev'), 0, 1e9));
  if (!post) refuse(404, 'path');
  if (!me.row && env.NEW && !await newcomer(db, net, now)) busy();
  const body = await read(request);
  if (path === '/v1/delete') {
    if (body.apple) await tellApple(body.apple, env, now);
    return forget(db, me);
  }
  if (path === '/v1/logout') return logout(db, me, body);
  if (path === '/v1/save') return save(db, me, body, today);
  if (on && path === '/v1/report') return report(db, me, body, today);
  if ((body.rules ?? 0) < RULES) refuse(409, 'old');
  if (group && !group[2]) refuse(404, 'path');
  if (path === '/v1/login') return login(db, me, body, today, env, now);

  await keep(db, me, body, today, on);
  if (path === '/v1/admin') return admin(db, me, body, today, now, refuse);
  if (path === '/v1/groups') await make(db, me, body, today);
  else if (group) await { join, leave, remove }[group[2]](db, me, group[1], body, today);
  else if (path !== '/v1/sync') refuse(404, 'path');
  const all = await lists(db, me, body, today, on);
  return on ? { ...all, world: await world(db, me.row.land, rowOf(me.row), today, now) } : all;
}

// ---- reading what a phone sends ----

const LETTERS = 16000, BYTES = 3 * LETTERS;

/** Stops at the limit: nobody can make the server swallow megabytes. */
async function read(request) {
  if (Number(request.headers.get('content-length')) > BYTES) refuse(413, 'size');
  const parts = [], from = request.body?.getReader();
  for (let size = 0; from;) {
    const { done, value } = await from.read();
    if (done) break;
    parts.push(value);
    if ((size += value.length) > BYTES) {
      from.cancel().catch(() => {});
      refuse(413, 'size');
    }
  }
  const text = await new Blob(parts).text();
  if (text.length > LETTERS) refuse(413, 'size');
  try {
    const body = JSON.parse(text);
    if (body && typeof body === 'object' && !Array.isArray(body)) return body;
  } catch { /* below */ }
  refuse(400, 'json');
}

const whole = (v, min, max) => (Number.isInteger(v) && v >= min && v <= max ? v : null);

/** Like cleanName in duel.dart: no line breaks and no signs that turn the writing round. */
export const clean = (v, letters) =>
  [...String(v ?? '').replace(/[\u0000-\u001f\u007f\u200b-\u200f\u2028-\u202e\u2066-\u2069<>]/g, ' ').replace(/\s+/g, ' ').trim()].slice(0, letters).join('').trim();

/** Nobody has to make an account: the phone invents a number and a secret, once.
 *  Who signed in may have more phones, each with a secret of its own. */
async function player(request, db, env) {
  const m = /^Bearer ([a-z0-9]{12})\.([A-Za-z0-9_-]{22,44})$/.exec(request.headers.get('authorization') ?? '');
  if (!m) refuse(401, 'key');
  const key = await sha256(m[2]);
  // the secret counts too, so that nobody can use up the turns of somebody else
  if (!may(env.PACE, `${m[1]}.${key}`)) busy();
  const row = await db.prepare('SELECT * FROM players WHERE id = ?').bind(m[1]).first();
  // his secret was taken away (logout): the game hears "login" and goes on as a phone that is signed out
  if (row && row.key !== key && !await db.prepare('SELECT 1 AS yes FROM phones WHERE player = ? AND key = ?').bind(m[1], key).first()) refuse(401, 'login');
  return { id: m[1], key, row };
}

/** Writes down his name and look, and what he played since the last time. [me.row] is then his row as it is now. */
async function keep(db, me, body, today, on) {
  const who = body.me ?? {}, name = clean(who.name, 12), hero = whole(who.hero, 0, 15) ?? 0, outfit = whole(who.outfit, 0, 15) ?? 0, frame = whole(who.frame, 0, 63) ?? 0, face = whole(who.face, 0, 255) ?? 0;
  // what his profile shows to his friends: furthest metres ever, stars, duels won
  const road = whole(who.road, 0, 100000) ?? 0, stars = whole(who.stars, 0, on ? 1e6 : 1000) ?? 0, wins = whole(who.wins, 0, 100000) ?? 0;
  const now = { name, hero, outfit, frame, face, road, stars, wins, ...(on ? standing(me.row, name, stars, who.land, today) : {}) }, r = me.row, work = [];
  const cols = Object.keys(now).filter((k) => r?.[k] !== now[k]), values = cols.map((k) => now[k]);
  if (!r) work.push(db.prepare(`INSERT INTO players (id, key, made, ${cols.join(', ')}) VALUES (?, ?, ?${', ?'.repeat(cols.length)})`).bind(me.id, me.key, today, ...values));
  else if (cols.length) work.push(db.prepare(`UPDATE players SET ${cols.map((k) => `${k} = ?`).join(', ')} WHERE id = ?`).bind(...values, me.id));
  me.row = { id: me.id, made: today, ...r, ...now };

  for (const d of Array.isArray(body.days) ? body.days.slice(0, 8) : []) {
    const day = whole(d?.day, 0, 1e6), points = whole(d?.points, 1, 20000);
    if (day === null || points === null || !open(day, today) || !/^[A-Za-z0-9_-]{20,3000}$/.test(d.run ?? '')) continue;
    // a better try takes the place of the old one, and only as often as there are tries
    work.push(db.prepare(`INSERT INTO days (player, day, points, run) VALUES (?, ?, ?, ?)
      ON CONFLICT (player, day) DO UPDATE SET points = excluded.points, run = excluded.run, sent = sent + 1
      WHERE excluded.points > points AND sent < ${TRIES}`).bind(me.id, day, points, d.run));
  }
  const month = whole(body.month?.month, 0, 1e5), metres = whole(body.month?.metres, 1, 100000);
  if (month !== null && metres !== null && month >= monthOf(today - 1) && month <= monthOf(today + 1)) {
    work.push(db.prepare(`INSERT INTO months (player, month, metres) VALUES (?, ?, ?)
      ON CONFLICT (player, month) DO UPDATE SET metres = excluded.metres WHERE excluded.metres > metres`).bind(me.id, month, metres));
  }
  if (work.length) await db.batch(work);
}

/** A week can still be sent on the day after it ended: a phone may have been
 *  without internet, and midnight is not everywhere at the same time. */
const open = (day, today) => weekOf(day) >= weekOf(today - 1) && day <= today + 1;

// ---- groups ----

async function peek(db, code, on) {
  // 2 and 3: a name that players reported, or that the owner took away (world.js)
  const g = await db.prepare(`SELECT g.name, ${on ? "CASE WHEN p.hide IN (2, 3) THEN '' ELSE p.name END" : 'p.name'} AS owner, (SELECT COUNT(*) FROM members WHERE grp = g.code) AS count
    FROM groups g LEFT JOIN players p ON p.id = g.owner WHERE g.code = ?`).bind(code).first();
  return g ?? refuse(404, 'group');
}

const letters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
const newCode = () => [...crypto.getRandomValues(new Uint32Array(6))].map((n) => letters[n % letters.length]).join('');

async function room(db, me) {
  const n = await db.prepare('SELECT COUNT(*) AS n FROM members WHERE player = ?').bind(me.id).first();
  if (n.n >= MAX_GROUPS) refuse(409, 'groups');
}

async function make(db, me, body, today) {
  await room(db, me);
  const code = newCode(), name = clean(body.name, 20) || clean(body.me?.name, 12);
  await db.batch([
    db.prepare('INSERT INTO groups (code, name, owner, week, month) VALUES (?, ?, ?, ?, ?)').bind(code, name, me.id, weekOf(today - 1) - 1, monthOf(today - 1) - 1),
    db.prepare('INSERT INTO members (grp, player, joined) VALUES (?, ?, ?)').bind(code, me.id, today),
  ]);
}

const find = async (db, code) => (await db.prepare('SELECT * FROM groups WHERE code = ?').bind(code).first()) ?? refuse(404, 'group');

async function join(db, me, code, body, today) {
  const g = await find(db, code), all = (await db.prepare('SELECT player FROM members WHERE grp = ?').bind(code).all()).results;
  if (all.some((m) => m.player === me.id)) return;
  if (all.length >= GROUP_SIZE) refuse(409, 'full');
  await room(db, me);
  // the medals of the old week belong to those who were there
  await close(db, g, today);
  await db.prepare('INSERT INTO members (grp, player, joined) VALUES (?, ?, ?)').bind(code, me.id, today).run();
}

async function leave(db, me, code) {
  await out(db, await find(db, code), me.id);
}

async function remove(db, me, code, body) {
  const g = await find(db, code);
  if (g.owner !== me.id || body.player === me.id) refuse(403, 'owner');
  await out(db, g, String(body.player ?? ''));
}

async function out(db, g, id) {
  await db.prepare('DELETE FROM members WHERE grp = ? AND player = ?').bind(g.code, id).run();
  const next = await db.prepare('SELECT player FROM members WHERE grp = ? ORDER BY joined, player LIMIT 1').bind(g.code).first();
  // the medals belong to the players and stay
  if (!next) await db.prepare('DELETE FROM groups WHERE code = ?').bind(g.code).run();
  else if (g.owner === id) await db.prepare('UPDATE groups SET owner = ? WHERE code = ?').bind(next.player, g.code).run();
}

// ---- signing in, and his progress ----

/** Ties this phone to the person who signed in. Answers with who he is and what
 *  he saved. The phone goes on under that number, with its own secret. */
async function login(db, me, body, today, env, now) {
  const who = await whoIs(body.kind, body.token, body.nonce, env, now);
  if (!who) refuse(403, 'login');
  const known = await db.prepare('SELECT player FROM logins WHERE kind = ? AND who = ?').bind(body.kind, who).first(), id = known?.player ?? me.id;
  if (!known) {
    // Apple and Google can lead to the same player, but never two people of one kind
    if (await db.prepare('SELECT 1 AS yes FROM logins WHERE player = ? AND kind = ?').bind(me.id, body.kind).first()) refuse(409, 'taken');
    await keep(db, me, body, today, isOn(env));
    await db.prepare('INSERT INTO logins (kind, who, player) VALUES (?, ?, ?)').bind(body.kind, who, me.id).run();
  } else if (id !== me.id) {
    await db.prepare('INSERT OR IGNORE INTO phones (player, key, made) VALUES (?, ?, ?)').bind(id, me.key, today).run();
    if (me.row && !await signed(db, me.id)) await merge(db, me.row, id);
  }
  return { player: id, ...await saved(db, { id }, null) };
}

const signed = async (db, id) => !!await db.prepare('SELECT 1 AS yes FROM logins WHERE player = ?').bind(id).first();

/** He played on this phone before he signed in: his groups, points and medals go along. */
async function merge(db, row, to) {
  const from = row.id;
  const of = async (id) => (await db.prepare('SELECT grp FROM members WHERE player = ?').bind(id).all()).results.map((m) => m.grp), his = await of(to);
  const work = [];
  for (const code of await of(from)) {
    if (!his.includes(code)) {
      if (his.length >= MAX_GROUPS) continue;
      his.push(code);
      work.push(db.prepare('UPDATE members SET player = ? WHERE grp = ? AND player = ?').bind(to, code, from));
    }
    work.push(db.prepare('UPDATE groups SET owner = ? WHERE code = ? AND owner = ?').bind(to, code, from));
  }
  for (const t of ['days', 'months', 'medals']) work.push(db.prepare(`UPDATE OR IGNORE ${t} SET player = ? WHERE player = ?`).bind(to, from));
  // his country and stars too, once the database knows them
  if ('land' in row) {
    const now = together(row, await db.prepare('SELECT * FROM players WHERE id = ?').bind(to).first() ?? {}), cols = Object.keys(now);
    if (cols.length) work.push(db.prepare(`UPDATE players SET ${cols.map((k) => `${k} = ?`).join(', ')} WHERE id = ?`).bind(...Object.values(now), to));
    for (const k of ['who', 'reporter']) work.push(db.prepare(`UPDATE OR IGNORE reports SET ${k} = ? WHERE ${k} = ?`).bind(to, from));
    work.push(db.prepare('DELETE FROM reports WHERE who = reporter'));
  }
  await db.batch(work);
  await moveAdmin(db, from, to);
  await forget(db, { id: from, row });
}

/** The secret of this phone opens nothing any more, or with [others] that of all his other phones: he lost one, or sold it.
 *  Only for who signed in: for everybody else the secret is the only way back. */
async function logout(db, me, { others }) {
  if (!await signed(db, me.id)) refuse(403, 'login');
  // the secret of his first phone stands in his own row, and no secret has an empty SHA-256
  await db.batch([
    db.prepare(`DELETE FROM phones WHERE player = ? AND key ${others ? '<>' : '='} ?`).bind(me.id, me.key),
    db.prepare(`UPDATE players SET key = '' WHERE id = ? AND key ${others ? '<>' : '='} ?`).bind(me.id, me.key),
  ]);
  return { out: true };
}

async function saved(db, me, rev) {
  const s = await db.prepare('SELECT rev, save FROM saves WHERE player = ?').bind(me.id).first();
  return !s ? { rev: 0 } : s.rev === rev ? { rev } : s;
}

/** [rev] is the last save this phone has seen. When another phone was faster,
 *  nothing is written and the answer holds that save: he chooses. */
async function save(db, me, body, today) {
  const rev = whole(body.rev, 0, 1e9), text = body.save;
  if (!await signed(db, me.id)) refuse(403, 'login');
  if (rev === null || typeof text !== 'string' || text.length > 12000 || !/^\{.*\}$/s.test(text)) refuse(400, 'save');
  await db.prepare(`INSERT INTO saves (player, rev, day, save) SELECT ?1, 1, ?2, ?3 WHERE ?4 = 0 OR EXISTS (SELECT 1 FROM saves WHERE player = ?1)
    ON CONFLICT (player) DO UPDATE SET rev = rev + 1, day = excluded.day, save = excluded.save WHERE rev = ?4 AND save <> excluded.save`).bind(me.id, today, text, rev).run();
  const s = await saved(db, me, null);
  return s.save === text ? { rev: s.rev } : { ...s, other: true };
}

/** Everything about him is gone, also his medals, his login and his progress. */
async function forget(db, me) {
  if (me.row && 'land' in me.row) await forgetWorld(db, me.row);
  await moveAdmin(db, me.id);
  for (const g of (await db.prepare('SELECT g.* FROM groups g JOIN members m ON m.grp = g.code WHERE m.player = ?').bind(me.id).all()).results) await out(db, g, me.id);
  await db.batch(['DELETE FROM days WHERE player = ?', 'DELETE FROM months WHERE player = ?', 'DELETE FROM medals WHERE player = ?',
    'DELETE FROM logins WHERE player = ?', 'DELETE FROM phones WHERE player = ?', 'DELETE FROM saves WHERE player = ?', 'DELETE FROM players WHERE id = ?'].map((q) => db.prepare(q).bind(me.id)));
  return { gone: true };
}

/** Players who are a month old and have never had anything: no star, no metre, no group, no login. Whoever is real and
 *  comes back after all is written down again by his next question, and has lost nothing. */
export async function sweep(db, now) {
  const has = ['members', 'days', 'months', 'medals', 'logins', 'phones', 'saves'].map((t) => `NOT EXISTS (SELECT 1 FROM ${t} WHERE player = p.id)`).join(' AND ');
  await db.prepare(`DELETE FROM players WHERE id IN (SELECT id FROM players p WHERE made < ? AND stars = 0 AND road = 0 AND wins = 0 AND top = 0 AND hide = 0
    AND ${has} AND NOT EXISTS (SELECT 1 FROM reports WHERE who = p.id OR reporter = p.id) LIMIT 5000)`).bind(Math.floor((now + ZONE) / DAY) - 30).run();
}

// ---- lists and medals ----

/** His five best days: missing two days of a week costs nothing. */
const weekScore = (points) => [...points].sort((a, b) => b - a).slice(0, COUNTED_DAYS).reduce((a, b) => a + b, 0);

/** Medals for the first three, but only for places with somebody behind them:
 *  alone there is nothing to win, and two players have one medal. */
export function medalists(scores) {
  const played = scores.filter((p) => p.score > 0);
  return played
    .map((p) => ({ ...p, place: 1 + played.filter((q) => q.score > p.score).length }))
    .filter((p) => p.place <= Math.min(3, played.length - 1));
}

/** Gives the medals of the weeks and months that are over. */
async function close(db, g, today) {
  const lastWeek = weekOf(today - 1) - 1, lastMonth = monthOf(today - 1) - 1;
  if (g.week >= lastWeek && g.month >= lastMonth) return;
  const work = [], members = (await db.prepare('SELECT player FROM members WHERE grp = ?').bind(g.code).all()).results.map((m) => m.player);
  const give = (kind, term, scores) => medalists(scores).forEach((p) => work.push(db.prepare('INSERT OR IGNORE INTO medals (grp, kind, term, player, place, score) VALUES (?, ?, ?, ?, ?, ?)').bind(g.code, kind, term, p.player, p.place, p.score)));

  for (let week = Math.max(g.week + 1, lastWeek - 7); week <= lastWeek; week++) {
    const rows = (await db.prepare('SELECT d.player, d.points FROM members m JOIN days d ON d.player = m.player WHERE m.grp = ? AND d.day BETWEEN ? AND ?').bind(g.code, week * 7 - 4, week * 7 + 2).all()).results;
    give('w', week, members.map((player) => ({ player, score: weekScore(rows.filter((r) => r.player === player).map((r) => r.points)) })));
  }
  for (let month = Math.max(g.month + 1, lastMonth - 2); month <= lastMonth; month++) {
    const rows = (await db.prepare('SELECT s.player, s.metres AS score FROM members m JOIN months s ON s.player = m.player WHERE m.grp = ? AND s.month = ?').bind(g.code, month).all()).results;
    give('m', month, rows);
  }
  work.push(db.prepare('UPDATE groups SET week = ?, month = ? WHERE code = ?').bind(lastWeek, lastMonth, g.code));
  // old roads are not needed any more
  work.push(db.prepare('DELETE FROM days WHERE day < ? AND player IN (SELECT player FROM members WHERE grp = ?)').bind(today - 70, g.code));
  await db.batch(work);
  g.week = lastWeek;
  g.month = lastMonth;
}

/** All his groups, as they stand on the day that his phone shows. */
async function lists(db, me, body, today, on) {
  const day = Math.min(today + 1, Math.max(today - 1, whole(body.day, 0, 1e6) ?? today)), week = weekOf(day), month = monthOf(day);
  const groups = (await db.prepare('SELECT g.* FROM groups g JOIN members m ON m.grp = g.code WHERE m.player = ? ORDER BY m.joined, g.code').bind(me.id).all()).results;
  const out = [];
  for (const g of groups) {
    await close(db, g, today);
    const [people, medals] = await db.batch([
      db.prepare(`SELECT p.id, p.name, p.hero, p.outfit, p.frame, p.face, p.road, p.stars, p.wins${on ? ', p.hide' : ''},
          (SELECT GROUP_CONCAT(d.day || ':' || d.points) FROM days d WHERE d.player = p.id AND d.day BETWEEN ? AND ?) AS days,
          (SELECT s.metres FROM months s WHERE s.player = p.id AND s.month = ?) AS metres
        FROM members m JOIN players p ON p.id = m.player WHERE m.grp = ?`).bind(week * 7 - 4, week * 7 + 2, month, g.code),
      // his medals from all groups, and his place in this one the last time
      db.prepare(`SELECT player, place, COUNT(*) AS n, SUM(grp = ?1 AND kind = 'w' AND term = ?2) AS week, SUM(grp = ?1 AND kind = 'm' AND term = ?3) AS month
        FROM medals WHERE player IN (SELECT player FROM members WHERE grp = ?1) GROUP BY player, place`).bind(g.code, week - 1, month - 1),
    ]);
    out.push({
      code: g.code,
      name: g.name,
      owner: g.owner,
      members: people.results.map((p) => {
        const days = Object.fromEntries((p.days ?? '').split(',').filter(Boolean).map((x) => x.split(':').map(Number))), mine = medals.results.filter((m) => m.player === p.id);
        return {
          id: p.id, name: p.id !== me.id && hidden(p.hide) ? '' : p.name, hero: p.hero, outfit: p.outfit, frame: p.frame, face: p.face, road: p.road, stars: p.stars, wins: p.wins,
          week: weekScore(Object.values(days)), played: Object.keys(days).length, today: days[day] ?? 0, metres: p.metres ?? 0,
          medals: [1, 2, 3].map((place) => mine.find((m) => m.place === place)?.n ?? 0),
          // his place in the week and the month before this one, 0 for none
          last: [mine.find((m) => m.week)?.place ?? 0, mine.find((m) => m.month)?.place ?? 0],
        };
      }),
    });
  }
  return { day, groups: out };
}

/** The run of somebody in one of his groups, to walk beside him. */
async function run(db, me, q) {
  const row = await db.prepare(`SELECT d.run, d.points FROM days d WHERE d.player = ? AND d.day = ?
    AND EXISTS (SELECT 1 FROM members a JOIN members b ON a.grp = b.grp WHERE a.player = ? AND b.player = d.player)`).bind(q.get('player') ?? '', Number(q.get('day')) || 0, me.id).first();
  return row ?? refuse(404, 'run');
}
