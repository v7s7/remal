// The lists of strangers: his country and the world by stars and by the furthest metres on the Endless Road, the countries,
// and the match of the week between two countries. All of it sleeps until the server has WORLD = "on". The rules are written down in docs/online.md.
import { LANDS } from './lands.js';
import { refuse, weekOf } from './lists.js';
import { rude } from './words.js';

export const isOn = (env) => env.WORLD === 'on';

/** So many players make a country count, and so many of its best make its number. */
export const TEAM = 20;
const TOP = 10, BEST = 3, LAND_DAYS = 30, REPORTS = 3, REPORTS_A_DAY = 5, STEADY_DAYS = 3, STEADY_STARS = 10, MINUTE = 60000, DAY = 86400000;

// ---- how many stars can be true ----

/** 25 December 2026, when the game went online, and the levels of the game (lib/core/levels.dart). */
const FIRST_DAY = 20812;
export const LEVELS = 70;
/** Three stars and a medal on hard for every level, and three stars a day from the Daily Challenge. A phone may
 *  already be in tomorrow. */
export const mostStars = (today) => LEVELS * 4 + 3 * (today + 2 - FIRST_DAY);

/** New stars that count on one day: thirty levels without a mistake. Who was away has up to three days together. */
export const A_DAY = 90;
const CATCH_UP = 3;

/** More metres than this nobody walks: computer players with a hundred thousand levels of every upgrade come 5,600 m far
 *  (tool/balance.dart endless). Whoever sends more is not in the lists of the road. */
export const FAR = 12000;
/** Nearly everybody has metres of his own, so places are counted in steps of so many metres. The first ten are exact. */
const STEP = 25;
const walked = (road) => (road <= FAR ? road : 0), stepOf = (metres) => Math.floor(metres / STEP);

/** Who may see his name: everybody, or nobody because of the word filter (1), of three reports until the owner has
 *  looked (2), or of the owner (3). With 4 the owner has said that this name is fine. */
const OPEN = 0, RUDE = 1, WAITS = 2, TAKEN = 3, KEPT = 4;
/** Reports count among friends too. The word filter is only for strangers. */
export const hidden = (hide) => hide === WAITS || hide === TAKEN;

const fresh = { name: '', land: '', landed: 0, top: 0, lim: 0, limday: 0, week: 0, base: 0, hide: OPEN };

/** What the world lists keep of him, after his phone sent [name], [sent] stars and the country [wish]. [r] is his row
 *  until now. `stars` is what the phone says; `top` is what the server believes, and it grows by [A_DAY] a day. */
export function standing(r, name, sent, wish, today) {
  const was = r ?? { ...fresh, made: today }, week = weekOf(today), stars = Math.min(sent, mostStars(today));
  const { made } = was, now = Object.fromEntries(Object.keys(fresh).map((k) => [k, was[k]]));
  // another name is a new question, but who was reported waits for the owner
  if (was.hide < WAITS || (was.hide !== WAITS && name !== was.name)) now.hide = rude(name) ? RUDE : OPEN;

  const moves = LANDS.has(wish) && wish !== was.land && (!was.land || today - was.landed >= LAND_DAYS);
  if (moves) Object.assign(now, { land: wish, landed: today });
  // his stars until today are old ones, whatever the server believes of them so far
  if (moves && !was.land) Object.assign(now, { week, base: stars, limday: made - 1 });
  if (now.land && stars > now.top) {
    if (now.limday !== today) Object.assign(now, { lim: now.top + A_DAY * Math.min(CATCH_UP, today - now.limday), limday: today });
    if (now.week !== week) Object.assign(now, { week, base: Math.max(now.base, now.top) });
    now.top = Math.max(now.top, Math.min(stars, now.lim));
  }
  // he brings no new stars of this week along from the old country
  if (moves && was.land) Object.assign(now, { week, base: Math.max(now.base, now.top) });
  return { ...now, name, stars };
}

/** He signed in on a phone that had played before ([from]): what his row [to] becomes. */
export function together(from, to) {
  // a name that was reported does not become clean by signing in
  const now = hidden(from.hide) ? { hide: WAITS } : {};
  if (!from.land) return now;
  if (!to.land) return { ...now, ...Object.fromEntries(['land', 'landed', 'top', 'lim', 'limday', 'week', 'base'].map((k) => [k, from[k]])) };
  const week = Math.max(from.week, to.week), base = (p) => (p.week === week ? p.base : Math.max(p.base, p.top)), max = (k) => Math.max(from[k], to[k]);
  return { ...now, top: max('top'), lim: max('lim'), limday: max('limday'), week, base: Math.max(base(from), base(to)) };
}

// ---- the lists, finished and stored ----

const HOLDS = 10 * MINUTE;
/** One count reads about five rows for each player. All counts of a day together may take so many of the 5 million that
 *  are free: with many players the lists hold longer than ten minutes. */
const READS = 2e6;
const NOBODY = { count: 0, steps: [], top: [] }, EMPTY = { ...NOBODY, lands: [], match: null, far: NOBODY };

const people = `SELECT id, land, MIN(stars, top) AS s, CASE WHEN week = ?1 THEN MAX(0, MIN(stars, top) - base) ELSE 0 END AS fresh,
  CASE WHEN hide IN (${OPEN}, ${KEPT}) THEN name ELSE '' END AS name, hero, outfit, frame, face, road, wins,
  CASE WHEN road <= ${FAR} THEN road ELSE 0 END AS far FROM players WHERE land <> ''`;
/** How many players have how many stars (or new stars of this week), with the name of one of them. */
const stepsOf = (stars, only) => `SELECT land, SUM(n) AS count, json_group_array(json_array(s, n, name)) AS steps
  FROM (SELECT land, ${stars} AS s, COUNT(*) AS n, MAX(name) AS name FROM (${people}) WHERE ${only} GROUP BY 1, 2) GROUP BY land`;
/** The same for the metres: how many stand on every step, with the one who stands lowest on it. */
const roadsOf = `SELECT land, SUM(n) AS count, json_group_array(json_array(m, n, name)) AS roads
  FROM (SELECT land, MIN(far) AS m, COUNT(*) AS n, name FROM (${people}) WHERE far > 0 GROUP BY land, far / ${STEP}) GROUP BY land`;
/** The first ten of the road in a country (l) and in the world (w). ?2 and ?3 as below. */
const furthest = `SELECT * FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY land ORDER BY far DESC, id) AS l, ROW_NUMBER() OVER (ORDER BY far DESC, id) AS w
  FROM (${people}) WHERE far > 0 AND (far >= ?3 OR far >= json_extract(?2, '$.' || land))) WHERE l <= ${TOP} OR w <= ${TOP}`;
/** The first ten of a country (l) and of the world (w), and the best three of the week (g). Ranking is dear, so it only
 *  looks at those who can be among them: ?2 holds the stars and new stars that this takes in every country, ?3 in the world. */
const firstOf = `SELECT * FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY land ORDER BY s DESC, id) AS l, ROW_NUMBER() OVER (ORDER BY s DESC, id) AS w,
    ROW_NUMBER() OVER (PARTITION BY land ORDER BY fresh DESC, s DESC, id) AS g
  FROM (${people}) WHERE s >= ?3 OR s >= json_extract(?2, '$.' || land || '[0]') OR fresh >= json_extract(?2, '$.' || land || '[1]'))
  WHERE l <= ${TOP} OR w <= ${TOP} OR g <= ${BEST}`;

const down = (a, b) => b[0] - a[0], byStars = (a, b) => b.stars - a.stars || (a.id < b.id ? -1 : 1), byRoad = (a, b) => b.road - a.road || (a.id < b.id ? -1 : 1);

/** The rounded average of the best twenty. */
export function average(steps) {
  let left = TEAM, sum = 0;
  for (const [stars, n] of steps) {
    const k = Math.min(n, left);
    sum += k * stars;
    if (!(left -= k)) break;
  }
  return Math.round(sum / TEAM);
}

/** His medals from the lists of his friends: gold, silver, bronze. */
async function medalsOf(db, ids) {
  const rows = (await db.prepare('SELECT player, place, COUNT(*) AS n FROM medals WHERE player IN (SELECT value FROM json_each(?)) GROUP BY player, place').bind(JSON.stringify(ids)).all()).results;
  const of = new Map(ids.map((id) => [id, [0, 0, 0]]));
  for (const r of rows) of.get(r.player)[r.place - 1] = r.n;
  return of;
}

/** The stars of the one on this place, or of the last one. */
const starsOn = (place, steps) => steps.find(([, n]) => (place -= n) <= 0)?.[0] ?? steps.at(-1)?.[0] ?? 0;

/** Counts all lists and stores them, one row for the world and one for every country. */
async function count(db, today) {
  const week = weekOf(today), [steps, news, before, roads] = await db.batch([
    db.prepare(stepsOf('s', 'true')).bind(week), db.prepare(stepsOf('fresh', 'fresh > 0')).bind(week), db.prepare('SELECT week, land, foe FROM matches WHERE week >= ?').bind(week - AGAIN.length),
    db.prepare(roadsOf).bind(week)]);
  const lands = new Map(steps.results.map((r) => [r.land, { count: r.count, steps: JSON.parse(r.steps).sort(down), top: [], match: null, far: { ...NOBODY, top: [] } }]));
  const fresh = new Map(news.results.map((r) => [r.land, JSON.parse(r.steps).sort(down)])), best = new Map([...lands.keys()].map((land) => [land, []]));
  const sum = new Map(), all = { count: 0, steps: [], top: [], lands: [], far: { ...NOBODY, top: [] } };
  for (const l of lands.values()) {
    all.count += l.count;
    for (const [stars, n, name] of l.steps) {
      const s = sum.get(stars);
      if (s) { s[1] += n; s[2] ||= name; } else sum.set(stars, [stars, n, name]);
    }
  }
  all.steps = [...sum.values()].sort(down);
  const on = new Map();
  for (const r of roads.results) {
    const far = lands.get(r.land)?.far;
    if (!far) continue;
    Object.assign(far, { count: r.count, steps: JSON.parse(r.roads).sort(down) });
    all.far.count += r.count;
    for (const [m, n, name] of far.steps) {
      const s = on.get(stepOf(m));
      if (s) { s[1] += n; if (m < s[0]) [s[0], s[2]] = [m, name]; } else on.set(stepOf(m), [m, n, name]);
    }
  }
  all.far.steps = [...on.values()].sort(down);

  const takes = Object.fromEntries([...lands].map(([land, l]) => [land, [starsOn(TOP, l.steps), Math.max(1, starsOn(BEST, fresh.get(land) ?? []))]]));
  const first = await db.prepare(firstOf).bind(week, JSON.stringify(takes), starsOn(TOP, all.steps)).all();
  const long = await db.prepare(furthest).bind(week, JSON.stringify(Object.fromEntries([...lands].map(([land, l]) => [land, Math.max(1, starsOn(TOP, l.far.steps))]))), Math.max(1, starsOn(TOP, all.far.steps))).all();
  const medals = await medalsOf(db, [...new Set([...first.results, ...long.results].map((r) => r.id))]);
  for (const { l, w, g, s, fresh: more, id, name, hero, outfit, frame, face, road, wins, land } of first.results) {
    const row = (stars) => ({ id, name, hero, outfit, frame, face, stars, road, wins, land, medals: medals.get(id) });
    // somebody may have come from a new country a moment ago
    if (!lands.has(land)) continue;
    if (l <= TOP) lands.get(land).top.push(row(s));
    if (w <= TOP) all.top.push(row(s));
    if (g <= BEST) best.get(land)[g - 1] = row(more);
  }
  for (const { l, w, s, id, name, hero, outfit, frame, face, road, wins, land } of long.results) {
    if (!lands.has(land)) continue;
    const row = { id, name, hero, outfit, frame, face, stars: s, road, wins, land, medals: medals.get(id) };
    if (l <= TOP) lands.get(land).far.top.push(row);
    if (w <= TOP) all.far.top.push(row);
  }
  for (const list of [all, ...lands.values()]) { list.top.sort(byStars); list.far.top.sort(byRoad); }

  all.lands = [...lands].filter(([, l]) => l.count >= TEAM).map(([land, l]) => ({ land, stars: average(l.steps), count: l.count }))
    .sort((a, b) => b.stars - a.stars || b.count - a.count || (a.land < b.land ? -1 : 1));

  // whoever has a match keeps it all week; two countries that become big enough meanwhile get one too
  const met = before.results.filter((m) => m.week < week), foes = new Map(before.results.filter((m) => m.week === week).map((m) => [m.land, m.foe]));
  const pairs = draw(all.lands.map((l) => l.land).filter((l) => !foes.has(l)), week, met).flatMap(([a, b]) => [[a, b], [b, a]]);
  for (const [a, b] of pairs) foes.set(a, b);
  for (const [a, b] of foes) {
    if (!lands.has(a)) continue;
    const [x, y] = [a, b].map((land) => average(fresh.get(land) ?? []));
    lands.get(a).match = { week, b, x, y, best: [best.get(a), best.get(b) ?? []] };
  }

  // D1 says how many rows it has billed, the SQLite of Node does not
  const read = [steps, news, first, roads, long].reduce((rows, r) => rows + (r.meta?.rows_read ?? 2 * all.count), 0);
  const wait = Math.max(HOLDS, Math.ceil((read * DAY) / READS)), save = JSON.stringify({ all, ...Object.fromEntries(lands) });
  await db.batch([
    ...pairs.map((p) => db.prepare('INSERT OR IGNORE INTO matches (week, land, foe) VALUES (?, ?, ?)').bind(week, ...p)),
    ...(pairs.length ? [db.prepare('DELETE FROM matches WHERE week < ?').bind(week - AGAIN.length)] : []),
    // a country in which nothing happened is not written again
    db.prepare(`INSERT INTO boards (name, body) SELECT key, value FROM json_each(?) WHERE true
      ON CONFLICT (name) DO UPDATE SET body = excluded.body WHERE body <> excluded.body`).bind(save),
    db.prepare("DELETE FROM boards WHERE name <> 'all' AND name NOT IN (SELECT value FROM json_each(?))").bind(JSON.stringify([...lands.keys()])),
    db.prepare("UPDATE boards SET wait = ?1 WHERE name = 'all' AND wait <> ?1").bind(wait),
  ]);
}

/** The stored lists of the world and of a country. Whoever comes first after ten minutes, or in a new week, has them
 *  counted; everybody else meanwhile gets the old ones. */
async function boards(db, land, today, now) {
  const load = async () => (await db.prepare("SELECT name, at, wait, week, body FROM boards WHERE name IN ('all', ?)").bind(land).all()).results, week = weekOf(today);
  let rows = await load();
  const old = rows.find((r) => r.name === 'all');
  if (!old || old.at + old.wait <= now || old.week < week) {
    try {
      // only one of those who come at the same moment gets a row back
      const mine = await db.prepare(`INSERT INTO boards (name, at, wait, week, body) VALUES ('all', ?1, ${HOLDS}, ?2, '{}')
        ON CONFLICT (name) DO UPDATE SET at = excluded.at, week = excluded.week WHERE at + wait <= excluded.at OR week < excluded.week RETURNING name`).bind(now, week).first();
      if (mine) {
        await count(db, today);
        rows = await load();
      }
    } catch (e) {
      // the old lists are better than no answer
      console.error(e);
    }
  }
  const read = (name) => ({ ...EMPTY, ...JSON.parse(rows.find((r) => r.name === name)?.body ?? '{}') });
  return [read('all'), land ? read(land) : EMPTY];
}

/** The part `world` of an answer. [land]: the country to look at. [him]: his row of the lists, or null for somebody
 *  who is in none of them. */
export async function world(db, land, him, today, now) {
  const week = weekOf(today), [all, own] = await boards(db, land, today, now);
  const seen = him && [...all.top, ...own.top, ...all.far.top, ...own.far.top].find((r) => r.id === him.id);
  // his place comes from the number of players with more stars: nobody is counted again
  const list = ({ steps, count: n, top }) => {
    if (!him) return { at: 0, count: n, next: null, top };
    const above = steps.filter(([stars]) => stars > him.stars), at = 1 + above.reduce((sum, s) => sum + s[1], 0), next = above.at(-1);
    return { at, count: Math.max(n, at), next: next ? { name: next[2], need: next[0] - him.stars + 1 } : null, top: [...top.filter((r) => r.id !== him.id), him].sort(byStars).slice(0, TOP) };
  };
  // the same for the road: exact among the first ten, behind them by the steps
  const metres = him ? walked(him.road) : 0;
  const roads = ({ steps, count: n, top }) => {
    if (!metres) return { at: 0, count: n, next: null, top };
    const rows = [...top.filter((r) => r.id !== him.id), him].sort(byRoad).slice(0, TOP);
    // as far as the tenth: they share that place, although only one of them stands in the list
    if (rows.includes(him) || rows.at(-1).road === metres) {
      const above = rows.filter((r) => r.road > metres), next = above.at(-1);
      return { at: above.length + 1, count: Math.max(n, rows.length), next: next ? { name: next.name, need: next.road - metres + 1 } : null, top: rows };
    }
    const above = steps.filter(([m]) => stepOf(m) > stepOf(metres)), at = Math.max(TOP + 1, 1 + above.reduce((sum, s) => sum + s[1], 0)), next = above.at(-1);
    return { at, count: Math.max(n, at), next: next ? { name: next[2], need: next[0] - metres + 1 } : null, top: rows };
  };
  const out = { mine: land ? list(own) : null, all: list(all), far: { mine: land ? roads(own.far) : null, all: roads(all.far) } }, m = own.match?.week === week ? own.match : null;
  if (him) him.medals = seen?.medals ?? ([out.all, out.mine, out.far.all, out.far.mine].some((l) => l?.top.includes(him)) ? (await medalsOf(db, [him.id])).get(him.id) : []);
  return {
    land,
    stars: him?.stars ?? 0,
    ...out,
    lands: all.lands,
    few: out.mine && out.mine.count < TEAM ? { count: out.mine.count, need: TEAM } : null,
    // his own name he always sees
    match: m && { a: land, b: m.b, x: m.x, y: m.y, days: (week + 1) * 7 - 4 - today, best: m.best.map((side) => side.map((r) => (r.id === him?.id ? { ...r, name: him.name } : r))) },
  };
}

/** His row of the lists, from his row in the database. */
export const rowOf = ({ id, name, hero, outfit, frame, face, stars, top, road, wins, land }) => (land ? { id, name, hero, outfit, frame, face, stars: Math.min(stars, top), road, wins, land } : null);

/** What anybody may look at who has no country yet: nothing about him is asked or kept. */
export const look = (db, land, today, now) => world(db, LANDS.has(land) ? land : '', null, today, now);

// ---- the match of the week ----

/** What it costs to meet again after one, two and three weeks. A place of distance costs 1. */
const AGAIN = [100, 6, 3], SPAN = 4, OUT = 2, OUT_AGAIN = 20;

/** Two by two, neighbours in strength, best first. The same list, week and past always give the same pairs. With an odd
 *  number one country has no match, not the same one twice in a row. [met]: the matches of the weeks before. */
export function draw(lands, week, met) {
  const last = new Set(met.map((m) => `${m.land} ${m.foe} ${week - m.week}`)), played = new Set(met.filter((m) => m.week === week - 1).map((m) => m.land));
  const price = (a, b) => AGAIN.reduce((sum, p, i) => sum + (last.has(`${a} ${b} ${i + 1}`) ? p : 0), 0), done = new Map();
  // the cheapest way for all from i on. taken: bit k is set when i + k already has a match. odd: somebody still has to sit out
  const best = (i, taken, odd) => {
    if (i === lands.length) return { cost: odd ? Infinity : 0 };
    if (taken & 1) return best(i + 1, taken >> 1, odd);
    const key = `${i} ${taken} ${odd}`;
    if (done.has(key)) return done.get(key);
    let found = { cost: Infinity };
    const offer = (cost, pair, rest) => { if (cost + rest.cost < found.cost) found = { cost: cost + rest.cost, pair, rest }; };
    for (let k = 1; k <= SPAN && i + k < lands.length; k++) {
      if (!(taken >> k & 1)) offer(k - 1 + price(lands[i], lands[i + k]), [lands[i], lands[i + k]], best(i + 1, (taken | 1 << k) >> 1, odd));
    }
    if (odd) offer(OUT + (played.size && !played.has(lands[i]) ? OUT_AGAIN : 0), null, best(i + 1, taken >> 1, false));
    done.set(key, found);
    return found;
  };
  const pairs = [];
  for (let b = best(0, 0, lands.length % 2 === 1); b; b = b.rest) if (b.pair) pairs.push(b.pair);
  return pairs;
}

// ---- names that somebody reported, and players who leave ----

/** Who may take part in hiding a name. To make a player costs nothing, so he has to be here for a few days, and to have
 *  played. His own phone hides the name at once in any case. */
const steady = (r, today) => today - r.made >= STEADY_DAYS && r.stars >= STEADY_STARS;

/** One report for each player and reporter. Three about the same name hide it until the owner has looked (names.js). */
export async function report(db, me, body, today) {
  if (!me.row) refuse(403, 'player');
  if (body.why !== 'name') refuse(400, 'why');
  const p = await db.prepare('SELECT id, name, land, hide FROM players WHERE id = ?').bind(String(body.who ?? '')).first();
  if (!p || p.id === me.id) refuse(404, 'who');
  // some a day and no more: three people together must not empty a whole list
  const more = async () => (await db.prepare('SELECT COUNT(*) AS n FROM reports WHERE reporter = ? AND day = ? AND who <> ?').bind(me.id, today, p.id).first()).n < REPORTS_A_DAY;
  if (p.name && p.hide < WAITS && steady(me.row, today) && await more()) {
    await db.prepare(`INSERT INTO reports (who, reporter, name, day) VALUES (?, ?, ?, ?)
      ON CONFLICT (who, reporter) DO UPDATE SET name = excluded.name, day = excluded.day WHERE name <> excluded.name`).bind(p.id, me.id, p.name, today).run();
    const n = await db.prepare('SELECT COUNT(*) AS n FROM reports WHERE who = ? AND name = ?').bind(p.id, p.name).first();
    if (n.n >= REPORTS) {
      await db.prepare(`UPDATE players SET hide = ${WAITS} WHERE id = ? AND hide < ${WAITS}`).bind(p.id).run();
      await strike(db, p, false);
    }
  }
  return { ok: true };
}

/** Takes his name, or with [gone] all of him, out of the finished lists at once and not with the next count. */
async function strike(db, { id, name, land }, gone) {
  const rows = (await db.prepare("SELECT name, body FROM boards WHERE name IN ('all', ?1) OR instr(body, ?2) > 0 OR instr(body, ?3) > 0").bind(land, id, JSON.stringify(name || id)).all()).results;
  const fix = (list) => (gone ? list.filter((r) => r.id !== id) : list.map((r) => (r.id === id ? { ...r, name: '' } : r))), work = [];
  for (const row of rows) {
    const b = { ...structuredClone(EMPTY), ...JSON.parse(row.body) };
    for (const list of [b, b.far]) {
      list.top = fix(list.top);
      list.steps = list.steps.map(([score, n, who]) => [score, n, who === name ? '' : who]);
    }
    if (b.match) b.match.best = b.match.best.map(fix);
    work.push(db.prepare('UPDATE boards SET body = ? WHERE name = ?').bind(JSON.stringify(b), row.name));
  }
  if (work.length) await db.batch(work);
}

/** He deletes his account: his reports, those about him, and his place in the lists. */
export async function forgetWorld(db, row) {
  await db.prepare('DELETE FROM reports WHERE who = ?1 OR reporter = ?1').bind(row.id).run();
  if (row.land) await strike(db, row, true);
}
