// TEST DATA. Made-up players for 13 Arab countries, so that the lists of countries and world can be looked at on this
// computer. None of them exists: names, stars and countries come from the lines below. It talks only to the server of
// dev.js on this computer and refuses every other address.
//
//   node server/dev.js 8787 build/world.db on      in one terminal
//   node server/crowd.js                           in another one (or: node server/crowd.js http://localhost:8788)
//
// They play with the real rules: they come ten days ago, again at the start of the week, and today with new stars.
import { weekOf } from './lists.js';

const url = new URL(process.argv[2] ?? 'http://localhost:8787');
if (url.protocol !== 'http:' || !['localhost', '127.0.0.1', '[::1]'].includes(url.hostname)) {
  console.error('Only for the server on this computer (http://localhost:…): these players must never reach a real one.');
  process.exit(1);
}

/** Country, players, and how good they are. Yemen has too few for the lists. */
const lands = [['sa', 46, 0.86], ['bh', 38, 0.83], ['kw', 31, 0.78], ['ae', 34, 0.74], ['qa', 24, 0.7], ['om', 27, 0.64], ['eg', 52, 0.6], ['iq', 40, 0.55], ['jo', 25, 0.5], ['ma', 29, 0.44], ['dz', 22, 0.4], ['sy', 21, 0.33], ['ye', 12, 0.3]];
const names = ['عزيز', 'بدر', 'سعود', 'نورة', 'فهد', 'مريم', 'خالد', 'عبود', 'لولوة', 'يوسف', 'حمد', 'سارة', 'راشد', 'بو علي', 'دانة', 'ماجد', 'سلمان', 'هند', 'تركي', 'جاسم', 'ريم', 'ناصر', 'عمر', 'شهد', 'زياد', 'طلال', 'أمينة', 'مشعل', 'كريم', 'الصقر', 'ليث', ''];
const DAY = 86400000, now = Date.now(), today = Math.floor((now + 3 * 3600000) / DAY), sunday = weekOf(today) * 7 - 4;

/** The same numbers every time. */
let seed = 7;
const random = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
const players = lands.flatMap(([land, count, skill]) => Array.from({ length: count }, () => {
  const old = Math.round(210 * skill * (0.25 + 0.75 * random()));
  return { land, old, more: random() < 0.3 ? 0 : Math.round(60 * skill * random()), name: names[Math.floor(random() * names.length)], hero: Math.floor(random() * 7), outfit: Math.floor(random() * 3), frame: Math.floor(random() * 4), face: Math.floor(random() * 17), road: Math.round(300 + 2500 * skill * random()), wins: Math.floor(30 * random()) };
}));

async function ask(path, at, body, id) {
  const r = await fetch(new URL(path, url), { method: body ? 'POST' : 'GET', redirect: 'error', headers: { 'x-now': String(at), 'content-type': 'application/json', ...(id ? { authorization: `Bearer ${id}.${id.repeat(2)}` } : {}) }, body: body && JSON.stringify(body) });
  if (!r.ok) throw new Error(`${path}: ${r.status} ${await r.text()}`);
  return r.json();
}
if (!(await ask('/v1/world', now - 10 * DAY)).world) {
  console.error('This server has the lists of countries switched off. Start it with: node server/dev.js 8787 build/world.db on');
  process.exit(1);
}
for (const [at, stars] of [[now - 10 * DAY, (p) => p.old], [(sunday - 1) * DAY + 9 * 3600000, (p) => p.old], [now, (p) => p.old + p.more]]) {
  for (const [i, p] of players.entries()) {
    const { land, name, hero, outfit, frame, face, road, wins } = p;
    await ask('/v1/sync', at, { rules: 1, day: Math.floor((at + 3 * 3600000) / DAY), me: { land, name, hero, outfit, frame, face, road, wins, stars: stars(p) } }, `crowdtest${String(i).padStart(3, '0')}`);
  }
}
// lists hold for ten minutes: asked a little later, everything is counted again
const { world } = await ask('/v1/world?land=bh', now + 11 * 60000);
console.log(`${players.length} test players. In the lists: ${world.all.count}\n${world.lands.map((l) => `${l.land} ${l.stars} (${l.count})`).join(', ')}`);
if (world.match) console.log(`${world.match.a} ${world.match.x} : ${world.match.y} ${world.match.b}, ${world.match.days} days to go`);
