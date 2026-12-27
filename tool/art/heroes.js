// The heroes: cuts them out of their sheets, splits them at the sash,
// finds their hands (so that any hero can hold any weapon) and paints outfits.
const path = require('path'), sharp = require('sharp');
const { key, take, crop, img } = require('./key');

const HEROES = ['archer', 'falconer', 'nokhatha', 'guard', 'knight', 'hunter', 'tracker'];
const RAW_UNIT = 100 / 850; // game units per pixel of the first archer paintings
const AB = RAW_UNIT / (1.08 * 1808 / 2400), C = 0.957 * RAW_UNIT / (0.74 * 1808 / 2400); // the same for the sheets

const hsl = (r, g, b) => {
  r /= 255; g /= 255; b /= 255; const mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn, l = (mx + mn) / 2; let h = 0;
  if (d) h = mx === r ? ((g - b) / d + 6) % 6 : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [h * 60, d ? d / (1 - Math.abs(2 * l - 1) + 1e-9) : 0, l];
};
const rgb = (h, s, l) => { const c = (1 - Math.abs(2 * l - 1)) * s, x = c * (1 - Math.abs(((h / 60) % 2) - 1)), m = l - c / 2, i = Math.floor(h / 60) % 6; return [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][i].map((v) => Math.max(0, Math.min(255, Math.round((v + m) * 255)))); };
const near = (h, a, w) => Math.abs(((h - a + 540) % 360) - 180) <= w;
// a painted colour is moved to a new hue; its light and shade stay
const to = (h, s, k = 1, add = 0) => (H, S, L) => [h, Math.min(1, s), Math.max(0, Math.min(1, L * k + add))];

// the vest of the archer in a new colour, and its light orange trim in gold
const trimmed = (hue, sat) => (h, s, l) => {
  const t = Math.max(0, Math.min(1, (l - 0.47) / 0.1)), k = t * t * (3 - 2 * t); if (!k) return [hue, sat, l * 0.95];
  const a = rgb(hue, sat, l * 0.95), b = rgb(42, 0.66, Math.min(0.8, l * 1.02)); return hsl(...a.map((v, i) => v + (b[i] - v) * k));
};

// what each hero wears and how to find it: hue, saturation, light, and the place
// in game units from the sash (X, Y down; 0 when he is falling or lying)
// the mountain guard's scarf has the colours of his coat: it is found by its shape,
// measured from the tip on his chest
const WRAP = [[0.5, 1], [4.4, -4.6], [5.4, -10], [5.7, -20], [2, -25.5], [-4, -27], [-11, -24.5], [-15, -18], [-12.6, -12.6], [-13.4, -9.5], [-12, -7], [-9.5, -6], [-5, -2.6]];
// when he cheers he turns his head: a line of its own
const WRAP_WIN = [[-0.4, 0.3], [2.6, -3.9], [2.9, -6], [2.3, -7.2], [2.2, -10.4], [2.3, -15.6], [2.9, -17.6], [2.4, -20.2], [0, -23], [-2.8, -24.4], [-6.4, -24.9], [-10.4, -24.1], [-13.6, -22], [-15.4, -18.4], [-15.8, -15.2], [-15, -11.8], [-13, -9.8], [-12, -9.6], [-12.7, -8.6], [-13.1, -7.7], [-12.1, -7.1], [-9.1, -5.1], [-6, -2.8], [-2.6, -0.6]];
const WRAP_TIP = { draw1: [3, -22], draw2: [4.6, -22], draw3: [3, -22], draw4: [4, -22], musket1: [4.5, -17.5], musket2: [5, -17.5], musket3: [2.6, -17.5], win: [0, -18.4] };
const inside = (x, y, p) => { let on = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > y) !== (p[j][1] > y) && x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) on = !on; return on; };
// where the captain falls, the far side of his vest is nearly grey: parts of the picture
const FLAP = { hit: [[[0.591, 0.447], [0.638, 0.415], [0.8, 0.525], [0.795, 0.572], [0.722, 0.576]], [[0.42, 0.2], [0.5, 0.18], [0.59, 0.32], [0.56, 0.335], [0.49, 0.27]]], fall: [[[0.505, 0.48], [0.575, 0.48], [0.575, 0.61], [0.505, 0.61]]], down: [[[0.55, 0.45], [0.67, 0.45], [0.67, 0.9], [0.55, 0.9]]] };
const CLOTH = {
  falconer: { vest: (h, s, l) => h > 86 && h < 182 && s > 0.18 && l < 0.34 },
  nokhatha: { vest: (h, s, l, X, Y, at, x, y) => (near(h, 214, 22) && s > 0.2 && l < 0.33) || (near(h, 214, 34) && s > 0.09 && l > 0.08 && l < 0.33 && FLAP[at?.pose]?.some((p) => inside(x, y, p))), check: (h, s, l) => near(h, 212, 24) && s > 0.2 && l >= 0.33 },
  guard: { turban: (h, s, l, X, Y, at) => (at.part ? false : at.scarf ? l > 0.1 && s > 0.08 && inside(X, Y, at.scarf) && !(h > 33 && h < 60 && s < 0.58 && l > 0.45) : !X && !Y ? near(h, 320, 55) && s > 0.12 : l > 0.13 && s > 0.08 && at.wrap && at.pose === 'win' ? inside(X - at.wrap[0], Y - at.wrap[1], WRAP_WIN) : l > 0.13 && s > 0.08 && at.wrap && inside(X - at.wrap[0], Y - at.wrap[1], WRAP) && !(Y - at.wrap[1] > -10 && h > 33 && h < 60 && s < 0.6) && !at.hands?.some((b) => X > b[0] && X < b[2] && Y > b[1] && Y < b[3])),
    coat: (h, s, l, X, Y, at) => Y < 41 && (at.part || at.scarf ? (near(h, 24, 13) && s > 0.31 && s < 0.62 && l > 0.06 && l < 0.45 && !(at.scarf && Y > -0.6)) || (near(h, 24, 16) && s > 0.28 && l > 0.05 && l < 0.2 && !(at.scarf && Y > -0.6)) : near(h, 22, 16) ? s > 0.16 && l > 0.07 && l < (h > 16 && h < 27 && s < 0.6 ? 0.43 : 0.33) : near(h, 44, 7) && s > 0.2 && l > 0.05 && l < 0.21) },
  knight: { robe: (h, s, l) => near(h, 2, 10) && s > 0.4 && l > 0.1, metal: (h, s, l) => s < 0.2 && l > 0.24 && l < 0.9 },
  hunter: { vest: (h, s, l) => h > 134 && h < 196 && s > 0.2 && l > 0.05 && l < 0.4 },
};
const OUTFITS = {
  archer: [null, { vest: trimmed(188, 0.55), robe: (h, s, l) => [222, 0.26, l * 0.36] }, { vest: trimmed(222, 0.62), robe: (h, s, l) => [215, 0.16, Math.min(1, l * 1.04)] }],
  falconer: [null, { vest: to(352, 0.55, 1.1), sash: to(40, 0.45, 1.1), check: (h, s, l) => [30, 0.06, l * 0.42] }, { vest: to(228, 0.3, 0.75), sash: to(42, 0.75, 1.5), check: to(214, 0.5, 0.9) }],
  nokhatha: [null, { vest: to(350, 0.55, 1.15), check: to(352, 0.55, 0.95) }, { vest: to(168, 0.6, 0.95), check: to(160, 0.45, 0.85) }],
  guard: [null, { turban: to(206, 0.5, 1.05), coat: to(216, 0.42, 1.15) }, { turban: to(8, 0.6, 0.95), coat: to(126, 0.3, 1.0) }],
  knight: [null, { robe: to(218, 0.62, 1.05) }, { robe: to(158, 0.62, 0.8), metal: (h, s, l) => [42, 0.62, l * 0.92] }],
  hunter: [null, { vest: to(14, 0.62, 1.15), sash: to(196, 0.5, 0.7) }, { vest: to(262, 0.4, 1.0), sash: to(172, 0.5, 0.72) }],
  tracker: [null, { coat: to(150, 0.45, 0.95) }, { coat: to(216, 0.55, 1.0) }],
};

// Cloth that is close to skin or leather in colour is found by its area: only
// pixels that are surely one thing are named here (what is not in the outfit stays
// as it is), and every other pixel follows the one it reaches without crossing a line
// of ink. So no speck of the old colour is left, and none of the new one on a belt.
const box = (at, X, Y, more = 0) => at.hands?.some((b) => X > b[0] - more && X < b[2] + more && Y > b[1] - more && Y < b[3] + more);
const ARROWS = { hit: [0, 0.13, 0.145, 0.235], fall: [0, 0.37, 0.12, 0.52], down: [0, 0.62, 0.09, 1], win: [0, 0.17, 0.175, 0.275] }; // his feathers when he leans or lies, in parts of the picture
// with a gun and when he cheers his belt hangs lower
const low = (at) => at.gun || at.pose === 'win';
// the fist on his hip when he cheers
const cheer = (at, X, Y) => at.pose === 'win' && X < -9.4 && Y > -2 && Y < 8;
// where he falls or lies nothing is at its usual place: parts of the picture
const strip = (a, b, c, d, high, wide) => (x, y) => { const t = Math.max(0, Math.min(1, ((x - a) * (c - a) + (y - b) * high * (d - b) * high) / ((c - a) ** 2 + ((d - b) * high) ** 2))); return Math.hypot(x - a - (c - a) * t, (y - b - (d - b) * t) * high) < wide; };
const within = (a, b, c, d) => (x, y) => x > a && x < c && y > b && y < d;
const FALLS = {
  hit: { belt: (x, y) => y > 0.735 || strip(0.352, 0.469, 0.59, 0.418, 1.248, 0.014)(x, y), head: (x, y) => x > 0.13 && x < 0.47 && y < 0.26 && !(x < 0.175 && y > 0.14), sash: within(0.3, 0.41, 0.74, 0.67) },
  fall: { belt: (x, y) => (x > 0.735 && y > 0.3) || strip(0.338, 0.678, 0.448, 0.581, 0.851, 0.014)(x, y), head: (x, y) => x > 0.1 && x < 0.4 && y < 0.385 && !(x < 0.17 && y > 0.35), sash: within(0.36, 0.5, 0.58, 0.82) },
  down: { belt: (x, y) => x > 0.845 || strip(0.538, 0.2, 0.52, 0.72, 0.312, 0.015)(x, y), head: (x, y) => x < 0.3 && y < 0.64 - Math.max(0, x - 0.18) * 3, sash: within(0.46, 0.15, 0.59, 0.78) },
};
// the band on his ghutra keeps its colour. It is as dark as a line of ink, but much thicker
const onHead = (at, X, Y, x, y) => (at.unit ? Y < -33 && Math.abs(X) < 14 : FALLS[at.pose].head(x, y)), agal = (light, is = () => true) => ['agal', (h, s, l, X, Y, at, x, y) => l < light && onHead(at, X, Y, x, y) && is(h, s, l), 1, false, 0.55];
// [name, what surely belongs to it, the smallest piece that counts, what of it gets the new colour,
// how far around it all has to be the same]
const AREAS = {
  archer: [
    ['eyes', (h, s, l) => near(h, 0, 12) && s > 0.6 && l < 0.2 && l > 0.05],
    agal(0.4),
    ['feathers', (h, s, l, X, Y, at, x, y) => h > 25 && l > 0.28 && (ARROWS[at.pose] ? ((b) => x > b[0] && y > b[1] && x < b[2] && y < b[3])(ARROWS[at.pose]) : X < -9.5 && Y < -30.5 && Y > -46), 0.3],
    // when he is hit: two fingers in front of the robe, and the corner of the vest between strap and belt
    ['fingers', (h, s, l, X, Y, at, x, y) => at.pose === 'hit' && x > 0.405 && x < 0.464 && y > 0.3 && y < 0.352 && h > 13 && h < 30 && s > 0.42 && l > 0.38, 0.3, false],
    ['vest', (h, s, l, X, Y, at, x, y) => at.pose === 'hit' && x > 0.488 && x < 0.535 && y > 0.3 && y < 0.356 && h > 7 && h < 26 && s > 0.54 && l > 0.17, 0.2],
    ['robe', (h, s, l, X, Y, at, x) => at.part ? (at.part === 'sleeve' && x < 0.8 ? l > 0.2 : h > 30 && h < 62 && l > 0.42) : Y < 41 && h < 62 && ((h > 29.5 && l > 0.72) || (h > 26 && s < 0.68 && l > 0.62) || (h > 26 && s < 0.5 && l > 0.42)), 3],
    ['skin', (h, s, l, X, Y, at) => h > 14 && h < (at.part ? 33 : 29.5) && s > 0.68 && l > 0.52 && l < 0.82 && (!at.unit || box(at, X, Y, 1) || Y > 38), 3],
    // the walking pictures are painted a little paler
    ['vest', (h, s, l, X, Y, at) => (at.unit < 0.12 && Y > 5 && Y < 22 && Math.abs(X) < 19 && h > 7 && h < 25 && s > 0.3 && l > 0.2 && l < 0.66) || h > 7 && h < 18 && s > (at.unit < 0.12 ? 0.38 : 0.55) && l > 0.2 && l < 0.5 && (!at.unit || (Math.abs(X) < (Y > 4 ? 19 : 11.5) && Y > -27 && Y < 22 && !box(at, X, Y))), 1.5],
    // below the belt is only the vest, and with a gun he wears no strap
    ['leather', (h, s, l, X, Y, at, x) => at.part ? !(at.part === 'sleeve' && x < 0.8) && h > 12 && h < 33 && s < 0.74 && l > 0.16 && l < 0.6 : h > 18 && h < 31 && s < 0.66 && l > 0.17 && l < 0.42 && !(at.unit && Math.abs(X) < 19 && Y > 5.5 && Y < 24) && !(at.gun && Math.abs(X) < 12 && Y > -27 && Y < -5.5 && !box(at, X, Y, 4)), 1.6],
  ],
  // his belt has the colour of his coat: only the line between them tells, and where he falls its place
  guard: [
    ['belt', (h, s, l, X, Y, at, x, y) => l > 0.1 && (at.unit ? Math.abs(X) < 10 && (low(at) ? Y > 0.8 && Y < 4 : Y > -1.6 && Y < 0.3) : FALLS[at.pose].belt(x, y)), 0.8, false],
    ['rest', (h, s, l, X, Y, at) => at.unit && l > 0.08 && (Math.abs(X) > 12.5 || (low(at) ? Y < -2.8 || Y > 6.5 : Y < -4.6 || Y > 2.6))],
    ['turban', (h, s, l, X, Y, at, x, y) => !at.unit && FALLS[at.pose].head(x, y) && (h > 262 || h < 28) && s > 0.24 && l > 0.2, 3],
    ['light', (h, s, l, X, Y, at) => !at.unit && ((l > 0.5 && h < 60) || (s < 0.24 && l > 0.2)), 0.8, false],
    ['coat', (h, s, l, X, Y, at) => !at.unit && h > 12 && h < 30 && s > 0.28 && s < 0.66 && l > 0.12 && l < 0.44, 0.8, (h, s, l) => l < 0.2 || (l < 0.47 && s < 0.68)],
  ],
  tracker: [
    ['coat', (h, s, l) => (h < 12.5 || h > 340) && s > 0.48 && l > 0.12 && l < 0.4, 2, (h, s, l) => (h < 17 || h > 330) && l < 0.5],
    ['light', (h, s, l) => (h > 17 && h < 50 && l > 0.14) || (s < 0.2 && l > 0.1), 0.8, false],
  ],
  hunter: [
    ['sash', (h, s, l, X, Y, at, x, y) => h > 30 && h < 48 && s > 0.66 && l > 0.28 && l < 0.7 && (at.unit ? Y > (at.pose === 'musket3' ? -4.4 : -6.2) && (Y < 7 ? Math.abs(X) < 14 : X > (at.pose === 'win' ? 2 : -1) && X < 11.6 && Y < 25) && !cheer(at, X, Y) : FALLS[at.pose].sash(x, y)), (at) => (at.pose === 'fall' || at.pose === 'down' ? 12 : 1.5)],
    ['green', (h, s, l) => h > 134 && h < 196 && s > 0.2 && l > 0.08 && l < 0.4],
    ['light', (h, s, l) => ((h > 10 && h < 60 && l > 0.14) || l > 0.8), 0.8, false],
  ],
  // his vest has a colour of its own, and its trim stays as it is
  falconer: [
    // a palm in shade is as red: where he falls only large pieces count, and never his front hand
    agal(0.3, (h, s) => s < 0.35 || (h > 24 && h < 330)),
    // (with a gun held low the shade of his fist is no cloth either)
    ['check', (h, s, l, X, Y, at) => X < 14 && !cheer(at, X, Y) && !(at.pose === 'musket3' && box(at, X, Y, 1)) && (((h > 330 || h < 22) && s > 0.35 && l > 0.32) || (l > 0.9 && h < 32)), (at) => (at.unit ? 1 : 12)],
    ['skin', (h, s, l, X, Y, at) => h > 20 && h < 38 && s > 0.62 && l > 0.45 && l < 0.86 && (!at.unit || box(at, X, Y, 1) || cheer(at, X, Y)), 3],
    ['robe', (h, s, l) => h > 36 && h < 50 && s > 0.4 && l > 0.5],
    ['leather', (h, s, l) => h > 24 && h < 50 && s < 0.66 && l > 0.12 && l < 0.45],
    ['sash', (h, s, l) => h > 54 && h < 86 && s > 0.36 && l > 0.12 && l < 0.42, 4],
    ['green', (h, s, l) => h > 90 && h < 182 && s > 0.18 && l > 0.1 && l < 0.42],
    ['eyes', (h, s, l) => h > 14 && h < 50 && s > 0.3 && l > 0.05 && l < 0.12],
  ],
};

const _areas = new WeakMap();
/** Which of the things in [AREAS] every pixel belongs to, counted from 1. */
function areas(im, hero, at) {
  if (_areas.has(im)) return _areas.get(im);
  const { w, h, data: d } = im, N = w * h, unit = at.unit ?? at.size, names = AREAS[hero], lab = new Uint8Array(N), light = new Float32Array(N), on = (i) => d[i * 4 + 3] >= 20;
  for (let i = 0; i < N; i++) {
    if (!on(i)) continue; const p = i * 4, [H, S, L] = hsl(d[p], d[p + 1], d[p + 2]); light[i] = L;
    const X = at.unit ? (i % w - at.x) * unit : 0, Y = at.unit ? (((i / w) | 0) - at.y) * unit : 0;
    lab[i] = names.findIndex(([, is]) => is(H, S, L, X, Y, at, (i % w) / w, i / w / h)) + 1;
  }
  const around = (i) => [i % w ? i - 1 : -1, i % w < w - 1 ? i + 1 : -1, i - w, i + w].filter((k) => k >= 0 && k < N);
  const least = (a) => (typeof a === 'function' ? a(at) : a ?? 0.8);
  names.forEach(([, , , , far], n) => { if (!far) return; const r = Math.max(2, Math.round(far / unit)), sum = new Int32Array((w + 1) * (h + 1));
    for (let y = 0; y < h; y++) for (let x = 0, line = 0; x < w; x++) sum[(y + 1) * (w + 1) + x + 1] = sum[y * (w + 1) + x + 1] + (line += lab[y * w + x] === n + 1);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { if (lab[y * w + x] !== n + 1) continue;
      const a = Math.max(0, x - r), b = Math.min(w, x + r + 1), c = Math.max(0, y - r), e = Math.min(h, y + r + 1);
      if (sum[e * (w + 1) + b] - sum[c * (w + 1) + b] - sum[e * (w + 1) + a] + sum[c * (w + 1) + a] < (b - a) * (e - c) * 0.94) lab[y * w + x] = 0;
    } });
  // the soft edge of a line is none of them, and a few pixels alone prove nothing
  const all0 = Uint8Array.from(lab); for (let i = 0; i < N; i++) if (lab[i]) { const x = i % w; let n = 0; for (let y = -2; y <= 2; y++) for (let k = Math.max(-2, -x); k <= Math.min(2, w - 1 - x); k++) if (all0[i + y * w + k] === lab[i]) n++; if (n < 14) lab[i] = 0; }
  const seen = new Uint8Array(N);
  for (let i = 0; i < N; i++) {
    if (seen[i] || !lab[i]) continue; const all = [i]; seen[i] = 1;
    for (let n = 0; n < all.length; n++) for (const k of around(all[n])) if (!seen[k] && lab[k] === lab[i]) { seen[k] = 1; all.push(k); }
    if (all.length * unit * unit < least(names[lab[i] - 1][2])) for (const k of all) lab[k] = 0;
  }
  // from there outwards, the cheapest way first; ink is the dearest
  const cost = new Float32Array(N).fill(1e9), row = [[]]; for (let i = 0; i < N; i++) if (lab[i]) { cost[i] = 0; row[0].push(i); }
  for (let c = 0; c < row.length; c++) for (const i of row[c] ?? []) {
    if (cost[i] < c - 1 || Math.round(cost[i]) !== c) continue;
    for (const k of around(i)) {
      if (!on(k)) continue; const p = i * 4, q = k * 4;
      const next = cost[i] + 1 + (Math.abs(d[p] - d[q]) + Math.abs(d[p + 1] - d[q + 1]) + Math.abs(d[p + 2] - d[q + 2])) / 12 + Math.max(0, 0.24 - light[k]) * 160;
      if (next < cost[k] - 0.01) { cost[k] = next; lab[k] = lab[i]; (row[Math.round(next)] ??= []).push(k); }
    }
  }
  _areas.set(im, lab); return lab;
}

/** [at]: where the sash is in this picture, when he stands: {x, y, unit}; the
 *  tip of his scarf and the boxes of his hands, in units from there. */
function dress(im, hero, outfit, at) {
  const look = OUTFITS[hero][outfit]; if (!look) return im;
  const lab = AREAS[hero] && areas(im, hero, at), d = Buffer.from(im.data);
  const parts = Object.entries(look).filter(([k]) => CLOTH[hero]?.[k]).map(([k, f]) => [CLOTH[hero][k], f]);
  const got = new Uint8Array(im.w * im.h), paint = (i, n) => { const p = i * 4, [H, S, L] = parts[n - 1][1](...hsl(im.data[p], im.data[p + 1], im.data[p + 2])); [d[p], d[p + 1], d[p + 2]] = rgb(H, S, L); got[i] = n; };
  for (let i = 0; i < im.w * im.h; i++) {
    const p = i * 4; if (d[p + 3] < 20) continue;
    const [h, s, l] = hsl(d[p], d[p + 1], d[p + 2]), X = at?.unit ? ((i % im.w) - at.x) * at.unit : 0, Y = at?.unit ? (((i / im.w) | 0) - at.y) * at.unit : 0;
    if (at?.skip?.((i % im.w) / im.w, i / im.w / im.h)) continue;
    const [name, , , which] = lab?.[i] ? AREAS[hero][lab[i] - 1] : [], own = look[name];
    if (own || which === false) { got[i] = 9; if (own && which !== false && l > 0.1 && (!which || which(h, s, l))) [d[p], d[p + 1], d[p + 2]] = rgb(...own(h, s, l)); continue; }
    if (h > 12 && h < 29.5 && s > 0.4 && at?.hands?.some((b) => X > b[0] && X < b[2] && Y > b[1] && Y < b[3])) { got[i] = 9; continue; } // skin
    for (let n = 0; n < parts.length; n++) if (parts[n][0](h, s, l, X, Y, at, (i % im.w) / im.w, i / im.w / im.h)) { paint(i, n + 1); break; }
  }
  // single pixels that were missed would sparkle: they follow their neighbours
  for (let pass = 0; pass < 3; pass++) { const was = Uint8Array.from(got); for (let i = im.w + 1; i < got.length - im.w - 1; i++) {
    if (was[i] || d[i * 4 + 3] < 20) continue; const p = i * 4; if (Math.max(d[p], d[p + 1], d[p + 2]) < 62 || at?.skip?.((i % im.w) / im.w, i / im.w / im.h)) continue;
    const c = Array(10).fill(0); for (const k of [-im.w - 1, -im.w, -im.w + 1, -1, 1, im.w - 1, im.w, im.w + 1]) c[was[i + k]]++;
    for (let n = 1; n <= parts.length; n++) if (c[n] >= (hero === 'guard' ? 5 : 4)) paint(i, n);
  } }
  return { ...im, data: d };
}

const solid = (im, x, y) => x >= 0 && y >= 0 && x < im.w && y < im.h && im.data[(y * im.w + x) * 4 + 3] > 120;
// the lit part of a hand: paler than leather, warmer than white cloth
const isSkin = (r, g, b) => { const [h, s, l] = hsl(r, g, b); return h > 24 && h < 38 && s > 0.66 && l > 0.56 && l < 0.8; };

/** The sash: 55 units above the soles, in the middle of the body. */
function sash(im, unit, from) {
  const cy = Math.round(im.h - 4 - 55 / unit), mid = from ?? im.w * 0.45, runs = [];
  for (let dy = -6; dy <= 6; dy += 3) { let s = -1; for (let x = 0; x <= im.w; x++) { const on = x < im.w && solid(im, x, cy + dy); if (on && s < 0) s = x; if (!on && s >= 0) { if (x - s > 12 / unit) runs.push([s, x]); s = -1; } } }
  runs.sort((a, b) => (b[1] - b[0]) - (a[1] - a[0]));
  return [runs[0] ? (runs[0][0] + runs[0][1]) / 2 : mid, cy, runs[0] ? runs[0][0] : 0, runs[0] ? runs[0][1] - runs[0][0] : 0];
}

/** The hand that holds the weapon out: always the far right of the picture. */
function frontHand(im, unit, palm) {
  const wide = Math.round(7.5 / unit); let y0 = im.h, y1 = 0;
  // the boots can reach as far right as a lowered hand: look above the knees only
  const low = im.h - Math.round(30 / unit); let x1 = 0;
  for (let y = 0; y < low; y++) for (let x = im.w - 1; x > x1; x--) if (solid(im, x, y)) { x1 = x; break; }
  for (let y = 0; y < low; y++) for (let x = x1 - wide; x <= x1; x++) if (solid(im, x, y)) { y0 = Math.min(y0, y); y1 = Math.max(y1, y); break; }
  // an open hand under a barrel: only the fingers, not the forearm below them
  if (palm) return { x: x1 - wide * 0.55, y: y0 + 5.2 / unit, box: [x1 - wide * 1.12, y0 - 1, x1 + 2, y0 + 7.4 / unit] };
  y1 = Math.min(y1, y0 + 9.4 / unit); // a wide cuff behind the fist is not part of it
  return { x: x1 - wide * 0.5, y: (y0 + y1) / 2, box: [x1 - wide * 1.12, y0 - 1, x1 + 2, y1 + 1] };
}

/** The other hand: the patch of skin closest to where the pose has it. */
function backHand(im, unit, cx, cy, [ex, ey]) {
  const W = im.w, H = im.h, seen = new Uint8Array(W * H), gx = cx + ex / unit, gy = cy + ey / unit, R = 10 / unit; let best = null;
  for (let s = 0; s < W * H; s++) {
    if (seen[s] || !solid(im, s % W, (s / W) | 0) || !isSkin(...im.data.subarray(s * 4, s * 4 + 3))) continue;
    const q = [s]; seen[s] = 1; let n = 0, sx = 0, sy = 0, x0 = W, x1 = 0, y0 = H, y1 = 0;
    while (q.length) { const p = q.pop(), x = p % W, y = (p / W) | 0; n++; sx += x; sy += y; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy, m = Y * W + X; if (X >= 0 && Y >= 0 && X < W && Y < H && !seen[m] && solid(im, X, Y) && isSkin(...im.data.subarray(m * 4, m * 4 + 3))) { seen[m] = 1; q.push(m); } } }
    const d = Math.hypot(sx / n - gx, sy / n - gy); if (n * unit * unit < 6 || d > R * 1.6) continue;
    const score = d * unit - Math.min(20, n * unit * unit) * 0.25, e = 0.7 / unit; if (!best || score < best.score) best = { score, x: x1 - 2.6 / unit, y: (y0 + y1) / 2 + e / 2, box: [Math.max(x0, x1 - 9.6 / unit) - e, y0 - e, x1 + e, y1 + 2 * e], n: n * unit * unit };
  }
  return best;
}

const POSES = ['draw1', 'draw2', 'draw3', 'draw4', 'musket1', 'musket2', 'musket3', 'win'];
// where the hand on the string or trigger is, in units from the sash
const BACK = { draw2: [1, -9], draw3: [-4, -22], draw4: [-3, -24], musket1: [2, -21], musket2: [3, -20], musket3: [-7, -9.5] };

async function cutHero(RAW, hero) {
  const opt = { warm: ['falconer', 'hunter'].includes(hero) ? 'edge' : 0.95 }, out = {};
  const sheet = async (s) => key(RAW + `heroes/${hero}_${s}.webp`, opt);
  for (const [i, s] of ['a', 'b'].entries()) {
    const k = await sheet(s), f = k.comps.slice(0, 4).sort((a, b) => a.x0 - b.x0);
    f.forEach((c, j) => { out[POSES[i * 4 + j]] = { im: take(k, [c.id], 4), unit: AB }; });
  }
  if (hero === 'archer') {
    for (const i of [1, 2, 3, 4]) { const k = await key(RAW + `walk${i}.png`, { warm: 0.92 }); out['low' + i] = { im: take(k, [k.comps[0].id], 4), unit: RAW_UNIT, bow: true }; }
    const k = await key(RAW + 'heroes/archer_c.webp', { warm: 0.9 }), three = k.comps.slice(0, 3).sort((a, b) => a.x0 - b.x0), big = 1644 / 1536;
    // these three were painted at another size than the rest
    for (const [i, [f, k0]] of [['hit', 0.86], ['fall', 0.797], ['down', 0.678]].entries()) out[f] = { im: take(k, [three[i].id], 3), unit: 0.1 / 0.704 / (k0 * big) };
  } else {
    const k = await sheet('c'), big = k.comps.slice(0, 7), top = big.filter((c) => c.y0 < k.H * 0.4).sort((a, b) => a.x0 - b.x0), low = big.filter((c) => c.y0 >= k.H * 0.4).sort((a, b) => a.x0 - b.x0);
    if (top.length !== 4 || low.length !== 3) throw new Error(`${hero}_c has ${top.length} + ${low.length} figures`);
    top.forEach((c, i) => { out['low' + (i + 1)] = { im: take(k, [c.id], 4), unit: C }; });
    ['hit', 'fall', 'down'].forEach((f, i) => { out[f] = { im: take(k, [low[i].id], 3), unit: C }; });
  }
  // in their walking pictures these two rest a hand on the belt, and he would have
  // three of them: their legs come from the picture with the gun
  if (['hunter', 'tracker'].includes(hero)) out.low1 = { im: out.musket1.im, unit: AB };
  const parts = Object.entries(out);
  for (const [p, f] of parts) {
    if (['hit', 'fall', 'down'].includes(p)) continue;
    [f.cx, f.cy, f.left, f.belt] = sash(f.im, f.unit);
    if (p.startsWith('low')) continue;
    // a lowered sleeve can touch the belt and make it look wider than it is
    if (p === 'draw1' || p === 'draw2') { const [, , l, w] = sash(out.draw4.im, out.draw4.unit); if (f.belt > w * 1.12) f.cx = f.left + w / 2; }
    if (p === 'win') { const [, , , w] = sash(out.draw4.im, out.draw4.unit); if (f.belt * f.unit > w * out.draw4.unit * 1.12) f.cx = f.left + f.belt - w * out.draw4.unit / f.unit / 2; }
    if (p !== 'win') f.front = frontHand(f.im, f.unit, p.startsWith('musket'));
    if (BACK[p]) f.back = backHand(f.im, f.unit, f.cx, f.cy, BACK[p]);
  }
  // the raised fist of the cheer is the highest thing in the picture's right half
  const w = out.win; let y0 = w.im.h, x0 = w.im.w, x1 = 0; for (let y = 0; y < w.im.h && y < y0 + 6 / w.unit; y++) for (let x = w.im.w >> 1; x < w.im.w; x++) if (solid(w.im, x, y)) { y0 = Math.min(y0, y); x0 = Math.min(x0, x); x1 = Math.max(x1, x); }
  w.front = { x: (x0 + x1) / 2, y: y0 + 4.5 / w.unit, box: [x0 - 2, y0 - 1, x1 + 2, y0 + 9 / w.unit] };
  return out;
}

// Where things are in <name>_rig.webp, in pixels: the middle of the arm opening, a feather and the mouth of the quiver;
// then on the sleeve the shoulder and the cuff, on the forearm the elbow. [k]: how much larger the arm is painted than he is.
const RIG = {
  archer: { hole: [286, 290], feather: [236, 160], mouth: [268, 222], sleeve: [1002, 365, 1196, 386], elbow: [990, 634], k: 1.56 },
  falconer: { hole: [294, 296], feather: [240, 165], mouth: [268, 226], sleeve: [1000, 368, 1192, 396], elbow: [990, 640], k: 1.56 },
  nokhatha: { hole: [290, 290], feather: [240, 165], mouth: [268, 226], sleeve: [1000, 374, 1198, 400], elbow: [990, 644], k: 1.56 },
  guard: { scarf: [[300, 125], [308, 85], [340, 54], [395, 38], [445, 42], [480, 66], [494, 95], [492, 125], [482, 152], [484, 185], [474, 222], [482, 250], [474, 277], [440, 293], [412, 277], [382, 256], [358, 230], [335, 224], [312, 226], [314, 206], [331, 178], [308, 165]], hole: [290, 290], feather: [240, 162], mouth: [272, 226], sleeve: [998, 372, 1198, 400], elbow: [985, 650], k: 1.56 },
  knight: { hole: [292, 290], feather: [240, 160], mouth: [276, 224], sleeve: [998, 376, 1192, 404], elbow: [982, 645], k: 1.56 },
  hunter: { hole: [290, 290], feather: [240, 162], mouth: [268, 226], sleeve: [998, 370, 1196, 400], elbow: [988, 640], k: 1.56 },
  tracker: { hole: [292, 296], feather: [238, 164], mouth: [270, 226], sleeve: [998, 372, 1194, 402], elbow: [985, 642], k: 1.56 },
};

/** A thicker line of ink around a part that is painted larger than he is. */
function inked(im, r) {
  const P = Math.ceil(r) + 2, w = im.w + 2 * P, h = im.h + 2 * P, d = Buffer.alloc(w * h * 4), a = new Uint8Array(w * h);
  for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) a[(y + P) * w + x + P] = im.data[(y * im.w + x) * 4 + 3];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let far = 9e9; const i = y * w + x;
    if (a[i] < 250) for (let dy = -P; dy <= P; dy++) for (let dx = -P; dx <= P; dx++) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h && a[Y * w + X] > 128) far = Math.min(far, Math.hypot(dx, dy)); }
    const ink = a[i] >= 250 ? 0 : Math.max(0, Math.min(1, r - far + 0.5)), s = a[i] / 255, p = i * 4, q = ((y - P) * im.w + x - P) * 4, all = s + ink * (1 - s);
    if (all <= 0) continue;
    for (const [z, v] of [36, 17, 9].entries()) d[p + z] = Math.round(((s ? im.data[q + z] * s : 0) + v * ink * (1 - s)) / all);
    d[p + 3] = Math.round(all * 255);
  }
  return { data: d, w, h, pad: P };
}

/** Cuts the picture of his body without the arm that shoots, and the two parts of that arm. */
async function cutRig(RAW, hero) {
  const cut = await cutHero(RAW, hero), old = cut.draw4, r = RIG[hero], k = await key(RAW + `heroes/${hero}_rig.webp`, { warm: ['falconer', 'hunter'].includes(hero) ? 'edge' : 0.95 });
  const [body, ...two] = k.comps.slice(0, 3), [up, low] = two.sort((a, b) => a.y0 - b.y0), im = take(k, [body.id], 4);
  // he is as tall as in his other pictures
  const unit = (old.im.h - 8) * old.unit / (im.h - 8), f = { im, unit };
  [f.cx, f.cy, f.left, f.belt] = sash(im, unit); f.front = frontHand(im, unit);
  const at = ([x, y]) => [(x - im.left - f.cx) * unit, (y - im.top - f.cy) * unit];
  const part = (id, c, [px, py], place, fist) => {
    const raw = take(k, [c.id], 4), t = inked(raw, 8 * (r.k - 1)), u = unit / r.k, x = px - raw.left + t.pad, y = py - raw.top + t.pad;
    // for the colours of his outfits it lies where the arm was painted before
    return { id, im: t, unit: u, x, y, at: { x: x - place[0] / u, y: y - place[1] / u, part: id }, hands: fist ? [[place[0] + fist[0], place[1] + fist[1], place[0] + fist[2], place[1] + fist[3]]] : [], raw };
  };
  // the fist is the skin at the end of the forearm
  let x0 = 1e9, x1 = 0, y0 = 1e9, y1 = 0; for (let y = low.y0; y <= low.y1; y++) for (let x = low.x0 + (low.x1 - low.x0) * 0.6 | 0; x <= low.x1; x++) { const p = (y * k.W + x) * 4; if (k.lab[y * k.W + x] === low.id && isSkin(...k.out.subarray(p, p + 3))) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); } }
  const u = unit / r.k, rel = (x, y) => [(x - r.elbow[0]) * u, (y - r.elbow[1]) * u], a = rel(x0, y0), b = rel(x1, y1);
  const parts = [part('sleeve', up, r.sleeve, [-10, -19]), part('fore', low, r.elbow, [-21, -19], [a[0] - 1, a[1] - 1, b[0] + 1.5, b[1] + 1.5])];
  const [mx, my] = at(r.mouth), [qx, qy] = at(r.feather);
  return { f, im, parts, scarf: r.scarf?.map(at), joints: { shoulder: at(r.hole), elbow: [(r.sleeve[2] - r.sleeve[0]) * u, (r.sleeve[3] - r.sleeve[1]) * u], fist: [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2], quiver: [qx, qy], mouth: [mx, my] } };
}

module.exports = { HEROES, OUTFITS, WRAP_TIP, cutHero, cutRig, dress, areas, hsl, rgb };
