// How often somebody may ask in a minute. Cloudflare runs many copies of the server at the same time, and each counts in its
// own memory. So this stops a flood and not somebody who is a little too fast: measured on the live server on 26 December
// 2026, a phone with a limit of 40 was refused from its 400th question on, and always after the 500th. Cloudflare's own
// counters ("ratelimits") refused nobody: 250 questions in nine seconds went through. New players stay in the database, so
// they are counted there, exactly (newcomer).

/** Many phones of one mobile network can share one address, so the two numbers for an address (everybody behind it, and
 *  players from there whom the server has never seen) are far above what they need. PACE is for one phone. */
export const LISTS = { DOOR: 300, NEW: 20, PACE: 40 };
/** Lines that one address opens to the rooms. Two friends need two, and a few more when a connection is bad. */
export const ROOMS = { DOOR: 60 };

const MINUTE = 60000, MOST = 20000;

/** One home or one mobile mast. An IPv6 address changes all the time behind its first half. */
export function netOf(ip) {
  if (!ip?.includes(':')) return ip ?? '';
  const [a, b] = ip.toLowerCase().split('::').map((s) => s.split(':').filter(Boolean)), gap = b ? Array(Math.max(0, 8 - a.length - b.length)).fill('0') : [];
  return [...a, ...gap, ...(b ?? [])].slice(0, 4).map((n) => n.replace(/^0+(?=.)/, '')).join(':');
}

/** One counter for every number of [limits]. [clock]: milliseconds. */
export function counters(limits, clock = Date.now) {
  return Object.fromEntries(Object.entries(limits).map(([name, most]) => {
    let turn, seen = new Map();
    return [name, (key) => {
      const now = Math.floor(clock() / MINUTE);
      // a new minute; and never more in the memory than fits: DOOR comes first, so nobody can fill it from one address
      if (now !== turn || seen.size >= MOST) [turn, seen] = [now, new Map()];
      const n = (seen.get(key) ?? 0) + 1;
      seen.set(key, n);
      return n <= most;
    }];
  }));
}

/** Whether one more new player from this address fits into this minute, counted for all copies of the server together. The
 *  address is not written down: of its hash only 16 bits, which one in 65,536 addresses has too. When the count itself
 *  fails he gets in: a limit must never be the reason that the lists stand still. */
export async function newcomer(db, net, now, most = LISTS.NEW) {
  if (!net) return true;
  try {
    const turn = Math.floor(now / MINUTE), [a, b] = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(net)));
    const [, count] = await db.batch([
      db.prepare('DELETE FROM doors WHERE turn < ?').bind(turn),
      db.prepare('INSERT INTO doors (door, turn, n) VALUES (?, ?, 1) ON CONFLICT (door) DO UPDATE SET n = n + 1 RETURNING n').bind(a * 256 + b, turn),
    ]);
    return count.results[0].n <= most;
  } catch (e) {
    console.error('No count of new players:', e.message);
    return true;
  }
}

/** False when it was too often. Without a counter (most tests) or an address everybody may go on. */
export const may = (counter, key) => !counter || !key || counter(key);
