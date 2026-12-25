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

// what each hero wears and how to find it: hue, saturation, light, and the place
// in game units from the sash (X, Y down; 0 when he is falling or lying)
// the mountain guard's scarf has the colours of his coat: it is found by its shape,
// measured from the tip on his chest
const WRAP = [[0.5, 1], [4.4, -4.6], [5.4, -10], [5.7, -20], [2, -25.5], [-4, -27], [-11, -24.5], [-15, -18], [-12.6, -12.6], [-13.4, -9.5], [-12, -7], [-9.5, -6], [-5, -2.6]];
const WRAP_TIP = { draw1: [3, -22], draw2: [4.6, -22], draw3: [3, -22], draw4: [4, -22], musket1: [4.5, -17.5], musket2: [5, -17.5], musket3: [2.6, -17.5], win: [0, -18.4] };
const inside = (x, y, p) => { let on = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > y) !== (p[j][1] > y) && x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) on = !on; return on; };
const CLOTH = {
  archer: { vest: (h, s, l, X, Y) => near(h, 12, X || Y ? 9 : 6) && s > 0.32 && l > 0.1 && l < 0.46 && Math.abs(X) < (Y > 4 ? 19 : 11.5) && Y > -27 && Y < 22, robe: (h, s, l, X, Y) => h > 21 && h < 62 && ((l > 0.76 && s > 0.04) || (l > 0.55 && h > 25 && s < 0.73) || (l > 0.5 && s < 0.46) || (Y < 41 && h > 25.5 && l > 0.36 && s < 0.5) || (Y < 41 && h > 30 && l > 0.22 && s < 0.5)) },
  falconer: { vest: (h, s, l) => h > 86 && h < 182 && s > 0.18 && l < 0.34, sash: (h, s, l) => near(h, 62, 22) && s > 0.2 && l < 0.42, check: (h, s, l) => l > 0.3 && ((s > 0.35 && (h > 330 || h < 17)) || (h < 27 && s > 0.5 && l > 0.74)) },
  nokhatha: { vest: (h, s, l) => near(h, 214, 22) && s > 0.2 && l < 0.33, check: (h, s, l) => near(h, 212, 24) && s > 0.2 && l >= 0.33 },
  guard: { turban: (h, s, l, X, Y, at) => (!X && !Y ? near(h, 320, 55) && s > 0.12 : l > 0.13 && s > 0.08 && at.wrap && inside(X - at.wrap[0], Y - at.wrap[1], WRAP) && !(Y - at.wrap[1] > -10 && h > 33 && h < 60 && s < 0.6) && !at.hands?.some((b) => X > b[0] && X < b[2] && Y > b[1] && Y < b[3])),
    coat: (h, s, l, X, Y) => Y < 41 && (Math.abs(Y) > 3 || Math.abs(X) > 13 || (!X && !Y)) && (near(h, 22, 16) ? s > 0.16 && l > 0.07 && l < 0.33 : near(h, 44, 7) && s > 0.2 && l > 0.05 && l < 0.21) },
  knight: { robe: (h, s, l) => near(h, 2, 10) && s > 0.4 && l > 0.1, metal: (h, s, l) => s < 0.2 && l > 0.24 && l < 0.9 },
  hunter: { vest: (h, s, l) => h > 134 && h < 196 && s > 0.2 && l > 0.05 && l < 0.4, sash: (h, s, l, X, Y) => near(h, 40, 6) && s > 0.7 && l > 0.3 && l < 0.66 && (!X && !Y || Y > -14) },
  tracker: { coat: (h, s, l) => near(h, 350, 16) && s > 0.24 && l > 0.05 && l < 0.5 },
};
const OUTFITS = {
  archer: [null, { vest: to(188, 0.55, 0.95), robe: (h, s, l) => [222, 0.26, l * 0.36] }, { vest: to(222, 0.62, 0.95), robe: (h, s, l) => [215, 0.16, Math.min(1, l * 1.04)] }],
  falconer: [null, { vest: to(352, 0.55, 1.1), sash: to(40, 0.45, 1.1), check: (h, s, l) => [30, 0.06, l * 0.42] }, { vest: to(228, 0.3, 0.75), sash: to(42, 0.75, 1.5), check: to(214, 0.5, 0.9) }],
  nokhatha: [null, { vest: to(350, 0.55, 1.15), check: to(352, 0.55, 0.95) }, { vest: to(168, 0.6, 0.95), check: to(160, 0.45, 0.85) }],
  guard: [null, { turban: to(206, 0.5, 1.05), coat: to(216, 0.42, 1.15) }, { turban: to(8, 0.6, 0.95), coat: to(126, 0.3, 1.0) }],
  knight: [null, { robe: to(218, 0.62, 1.05) }, { robe: to(158, 0.62, 0.8), metal: (h, s, l) => [42, 0.62, l * 0.92] }],
  hunter: [null, { vest: to(14, 0.62, 1.15), sash: to(196, 0.5, 0.7) }, { vest: to(262, 0.4, 1.0), sash: to(172, 0.5, 0.72) }],
  tracker: [null, { coat: to(150, 0.45, 0.95) }, { coat: to(216, 0.55, 1.0) }],
};

/** [at]: where the sash is in this picture, when he stands: {x, y, unit}; the
 *  tip of his scarf and the boxes of his hands, in units from there. */
function dress(im, hero, outfit, at) {
  const look = OUTFITS[hero][outfit]; if (!look) return im;
  const d = Buffer.from(im.data), parts = Object.entries(look).map(([k, f]) => [CLOTH[hero][k], f]);
  const got = new Uint8Array(im.w * im.h), paint = (i, n) => { const p = i * 4, [H, S, L] = parts[n - 1][1](...hsl(im.data[p], im.data[p + 1], im.data[p + 2])); [d[p], d[p + 1], d[p + 2]] = rgb(H, S, L); got[i] = n; };
  for (let i = 0; i < im.w * im.h; i++) {
    const p = i * 4; if (d[p + 3] < 20) continue;
    const [h, s, l] = hsl(d[p], d[p + 1], d[p + 2]), X = at?.unit ? ((i % im.w) - at.x) * at.unit : 0, Y = at?.unit ? (((i / im.w) | 0) - at.y) * at.unit : 0;
    if (at?.skip?.((i % im.w) / im.w, i / im.w / im.h)) continue;
    if (h > 12 && h < 29.5 && s > 0.4 && at?.hands?.some((b) => X > b[0] && X < b[2] && Y > b[1] && Y < b[3])) { got[i] = 9; continue; } // skin
    for (let n = 0; n < parts.length; n++) if (parts[n][0](h, s, l, X, Y, at)) { paint(i, n + 1); break; }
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

module.exports = { HEROES, OUTFITS, WRAP_TIP, cutHero, dress, hsl, rgb };
