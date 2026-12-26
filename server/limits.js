// How often somebody may ask. Cloudflare counts for us ([[ratelimits]] in wrangler.toml): roughly, in each of its places
// for itself, for a minute, and nothing of it is written down. The numbers stand in wrangler.toml.

/** One home or one mobile mast. An IPv6 address changes all the time behind its first half. */
export function netOf(ip) {
  if (!ip?.includes(':')) return ip ?? '';
  const [a, b] = ip.toLowerCase().split('::').map((s) => s.split(':').filter(Boolean)), gap = b ? Array(Math.max(0, 8 - a.length - b.length)).fill('0') : [];
  return [...a, ...gap, ...(b ?? [])].slice(0, 4).map((n) => n.replace(/^0+(?=.)/, '')).join(':');
}

/** False when it was too often. Without a counter (tests, an older setting), or when the counter itself fails, everybody
 *  may go on: a limit must never be the reason that the lists stand still. */
export async function may(counter, key) {
  if (!counter || !key) return true;
  try {
    return (await counter.limit({ key })).success;
  } catch (e) {
    console.error('No limit', e.message);
    return true;
  }
}

/** The counters of wrangler.toml for tests and for the server on this computer, but exact. [clock]: milliseconds. */
export function counters(toml, clock = Date.now) {
  return Object.fromEntries([...toml.matchAll(/^\[\[ratelimits\]\]\s+name = "(\w+)"[\s\S]*?limit = (\d+)[,\s]+period = (\d+)/gm)].map(([, name, limit, period]) => {
    const seen = new Map();
    return [name, {
      limit: async ({ key }) => {
        const turn = Math.floor(clock() / 1000 / period), n = 1 + (seen.get(key)?.turn === turn ? seen.get(key).n : 0);
        seen.set(key, { turn, n });
        return { success: n <= +limit };
      },
    }];
  }));
}
