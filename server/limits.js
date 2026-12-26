// How often somebody may ask in a minute. Every running copy of the server counts in its own memory, and nothing is written
// down. Cloudflare usually runs one or a few copies for the few places that talk to it, so somebody may get in some times as
// often as the number says. Cloudflare's own counters ("ratelimits") let everything through on 26 December 2026: 250
// questions in nine seconds with a limit of 40.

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

/** False when it was too often. Without a counter (most tests) or an address everybody may go on. */
export const may = (counter, key) => !counter || !key || counter(key);
