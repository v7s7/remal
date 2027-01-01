// What the owner decides for all players while they play, and the few numbers he sees.
//
//   GET  /v1/now?d&w&m&n&b=ios14   every phone asks this now and then: how the game is set. The letters are there with its
//                                  first question of a day, a week, a month, and ever. Only how many came is written down.
//   POST /v1/admin                 only for who is in the table `admins`: the numbers, and with {set: {name: value}} a change
//   POST /v1/admin {code}          a code that `node server/admin.js` made puts this player into that table. It works once
import { sha256 } from './login.js';

/** Everything that can be set, and what it can be. The first is what the game does when nothing was chosen.
 *  Since 1 January 2027 everybody walks forward (the owner): older games, which still ask for it, hear nothing else. */
export const SETTINGS = { walk: ['ahead'] };
export const CODE_DAYS = 30;

const HOLD = 20000, usual = () => Object.fromEntries(Object.entries(SETTINGS).map(([name, [first]]) => [name, first]));
const kept = new WeakMap();

/** How the game is set, and after how many seconds a phone in a run asks again. With so many phones on a day that the free
 *  plan would come to its end (100,000 questions), they ask less often. Kept for 20 seconds, so that many phones do not ask
 *  the database each time. When it cannot be read, the last ones stay: the game must never wait for this. */
export async function settings(db, now, today) {
  const had = kept.get(db);
  if (had && now - had.at < HOLD && now >= had.at) return had;
  try {
    const [all, phones] = await db.batch([db.prepare("SELECT name, value FROM settings WHERE name <> 'code'"), db.prepare("SELECT n FROM counts WHERE what = 'd' AND term = ?").bind(today)]), set = usual();
    for (const { name, value } of all.results) if (SETTINGS[name]?.includes(value)) set[name] = value;
    const it = { at: now, set, every: Math.min(3600, Math.max(120, Math.ceil((phones.results[0]?.n ?? 0) / 10))) };
    kept.set(db, it);
    return it;
  } catch (e) {
    console.error('No settings:', e.message);
    return had ?? { set: usual(), every: 600 };
  }
}

export const weekOf = (day) => Math.floor((day + 4) / 7);
export const monthOf = (day) => { const d = new Date(day * 86400000); return d.getUTCFullYear() * 12 + d.getUTCMonth(); };

/** Counts a phone, without a word about which one it is. */
export async function count(db, q, today) {
  const build = /^(ios|android|web|other)(\d{1,4})$/.exec(q.get('b') ?? '');
  const what = [['d', today], ['w', weekOf(today)], ['m', monthOf(today)], ['n', today]].filter(([k]) => q.has(k));
  if (build && q.has('d')) what.push([`b${build[1]} ${+build[2]}`, today]);
  if (!what.length) return;
  try {
    await db.batch(what.map(([k, term]) => db.prepare('INSERT INTO counts (what, term, n) VALUES (?, ?, 1) ON CONFLICT (what, term) DO UPDATE SET n = n + 1').bind(k, term)));
  } catch (e) {
    console.error('Not counted:', e.message);
  }
}

/** [me.row] is there: a player whose secret was checked. */
export async function admin(db, me, body, today, now, refuse) {
  if (typeof body.code === 'string') await enter(db, me, body.code, today, refuse);
  else if (!await db.prepare('SELECT 1 AS yes FROM admins WHERE player = ?').bind(me.id).first()) refuse(403, 'admin');
  if (body.set !== undefined) {
    const all = Object.entries(body.set ?? {});
    if (!all.length || all.some(([name, value]) => !Object.hasOwn(SETTINGS, name) || !SETTINGS[name].includes(value))) refuse(400, 'set');
    await db.batch(all.map(([name, value]) => db.prepare('INSERT INTO settings (name, value, at, who) VALUES (?, ?, ?, ?) ON CONFLICT (name) DO UPDATE SET value = excluded.value, at = excluded.at, who = excluded.who').bind(name, value, now, me.id)));
    kept.delete(db);
  }
  return { ...await numbers(db, today), now: (await settings(db, now, today)).set };
}

async function enter(db, me, code, today, refuse) {
  // at + 30 days: a code that nobody used ends by itself
  const hash = await sha256(code.replace(/[^0-9A-Za-z]/g, '').toUpperCase());
  const used = await db.prepare("DELETE FROM settings WHERE name = 'code' AND value = ? AND at >= ? RETURNING name").bind(hash, today - CODE_DAYS).first();
  if (!used) refuse(403, 'code');
  await db.prepare('INSERT OR IGNORE INTO admins (player, made) VALUES (?, ?)').bind(me.id, today).run();
}

/** He signed in and goes on as player [to], or, without it, wants to be gone. */
export async function moveAdmin(db, from, to) {
  try {
    if (to) await db.prepare('UPDATE OR IGNORE admins SET player = ? WHERE player = ?').bind(to, from).run();
    await db.prepare('DELETE FROM admins WHERE player = ?').bind(from).run();
  } catch (e) {
    // a database from before this table: then nobody is an admin
    console.error('No admins:', e.message);
  }
}

async function numbers(db, today) {
  const [counts, people] = await db.batch([
    db.prepare("SELECT what, term, n FROM counts WHERE (term > ?1 - 14 AND term <= ?1 AND (what IN ('d', 'n') OR what LIKE 'b%')) OR (what = 'w' AND term = ?2) OR (what = 'm' AND term = ?3)").bind(today, weekOf(today), monthOf(today)),
    db.prepare(`SELECT (SELECT COUNT(*) FROM players) AS players, (SELECT COUNT(DISTINCT player) FROM logins) AS logins, (SELECT COUNT(*) FROM groups) AS groups,
      (SELECT COUNT(*) FROM days WHERE day = ?) AS road, (SELECT COUNT(*) FROM players WHERE hide = 2) AS hidden`).bind(today),
  ]);
  const of = (what, term) => counts.results.find((c) => c.what === what && c.term === term)?.n ?? 0, builds = {};
  for (const c of counts.results) if (c.what[0] === 'b' && c.term >= today - 1) builds[c.what.slice(1)] = Math.max(builds[c.what.slice(1)] ?? 0, c.n);
  return {
    day: today, week: of('w', weekOf(today)), month: of('m', monthOf(today)), fresh: of('n', today),
    days: Array.from({ length: 14 }, (_, i) => of('d', today - 13 + i)),
    builds: Object.entries(builds).sort((a, b) => b[1] - a[1]).slice(0, 6),
    ...people.results[0],
  };
}
