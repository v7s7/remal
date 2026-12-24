// art/raw (green-screen paintings) -> assets/images (what the game loads)
//                                  -> lib/core/art_data.g.dart (measured sizes and pivots)
// Run: cd tool/art && npm install && npm run build
const path = require('path'), fs = require('fs'), sharp = require('sharp');
const { key, take, crop, img, label } = require('./key');
const ROOT = path.join(__dirname, '..', '..'), RAW = path.join(ROOT, 'art', 'raw') + path.sep, OUT = path.join(ROOT, 'assets', 'images') + path.sep;
fs.mkdirSync(OUT, { recursive: true });
fs.copyFileSync(RAW + 'logo.webp', OUT + 'logo.webp'); // the owner's logo, used exactly as it came
const PX = 4.2; // picture pixels per game unit (sharp on big phones and tablets)
const data = { sprites: {} };

// [margin]: clear pixels around the picture. Android's renderer mixes opposite
// edges of tinted pictures, which draws a thin frame around them without it.
const save = async (im, name, unitsHigh, q = 90, margin = 0) => {
  const s = Math.min(1, unitsHigh * PX / im.h), w = Math.max(1, Math.round(im.w * s)), h = Math.max(1, Math.round(im.h * s));
  let out = img(im).resize(w, h, { kernel: 'lanczos3' });
  if (margin) out = sharp(await out.png().toBuffer()).extend({ top: margin, bottom: margin, left: margin, right: margin, background: { r: 0, g: 0, b: 0, alpha: 0 } });
  await out.webp({ quality: q, alphaQuality: 95, effort: 5 }).toFile(OUT + name + '.webp');
  return { w, h };
};

// ---------- hero ----------
const FRAMES = { // sash centre (cx, cy) measured in the trimmed picture
  draw1: [218, 382], draw2: [182, 382], draw3: [205, 482], draw4: [200, 507],
  walk1: [207, 503], walk2: null, walk3: null, walk4: null,
  musket1: [185, 382], musket2: [175, 382], musket3: [202, 382],
};
const LIMBS = { // centre line of the two bow limbs
  draw1: [[[494, 70], [477, 93], [474, 128], [488, 174], [500, 221], [503, 262], [500, 297], [483, 331], [465, 355]], [[442, 407], [440, 459], [421, 500], [384, 544], [337, 576], [305, 595], [291, 628]]],
  draw2: [[[407, 52], [392, 72], [395, 110], [409, 157], [428, 203], [434, 250], [428, 285], [409, 320], [395, 343]], [[374, 401], [370, 448], [347, 488], [308, 529], [262, 560], [233, 585], [222, 620]]],
  draw3: [[[333, 9], [334, 41], [355, 76], [395, 110], [430, 151], [451, 198], [453, 238], [449, 273]], [[447, 337], [453, 395], [448, 436], [424, 477], [390, 512], [360, 541], [343, 576], [343, 610]]],
  draw4: [[[345, 9], [347, 44], [370, 79], [407, 114], [442, 151], [465, 198], [472, 238], [465, 273]], [[467, 343], [471, 401], [463, 448], [440, 486], [401, 521], [372, 552], [355, 587], [353, 619]]],
};
const STRINGS = { draw1: [[477, 99], [305, 593]], draw2: [[242, 290], [232, 593]] };
const segDist = (x, y, a, b) => { const dx = b[0] - a[0], dy = b[1] - a[1], t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy))); return Math.hypot(x - a[0] - t * dx, y - a[1] - t * dy); };
const lineDist = (x, y, pts) => { let d = 1e9; for (let i = 0; i + 1 < pts.length; i++) d = Math.min(d, segDist(x, y, pts[i], pts[i + 1])); return d; };
const lum = (r, g, b) => 0.3 * r + 0.59 * g + 0.11 * b;
const isSkin = (r, g, b) => r > 120 && r - b > 55 && r - g > 28 && r - g < 85 && b > 45;

// everything that belongs to the body (not the bow) below the sash
function bodyMask(im, cx, cy) {
  const { data: d, w: W, h: H } = im, a = new Uint8Array(W * H), R = 3;
  for (let i = 0; i < W * H; i++) a[i] = d[i * 4 + 3] > 40 ? 1 : 0;
  const er = new Uint8Array(W * H);
  for (let y = R; y < H - R; y++) for (let x = R; x < W - R; x++) {
    if (!a[y * W + x]) continue; let ok = 1;
    for (let k = -R; k <= R && ok; k++) if (!a[(y + k) * W + x] || !a[y * W + x + k]) ok = 0; er[y * W + x] = ok;
  }
  const m = new Uint8Array(W * H), q = [], y0 = Math.round(cy - 42);
  const seed = Math.round(cy + 120) * W + cx; m[seed] = 1; q.push(seed);
  while (q.length) { const p = q.pop(), x = p % W, y = (p / W) | 0; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X < 0 || X >= W || Y < y0 || Y >= H) continue; const n = Y * W + X; if (er[n] && !m[n]) { m[n] = 1; q.push(n); } } }
  const g = new Uint8Array(W * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (m[y * W + x]) for (let dy = -R - 1; dy <= R + 1; dy++) for (let dx = -R - 1; dx <= R + 1; dx++) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= y0 && X < W && Y < H) g[Y * W + X] = 1; }
  return g;
}

const ramp = (stops, t) => { t = Math.max(0, Math.min(1, t)) * (stops.length - 1); const i = Math.min(stops.length - 2, Math.floor(t)), f = t - i; return stops[i].map((v, c) => v + (stops[i + 1][c] - v) * f); };
const BOW_LOOK = [null, [[42, 16, 10], [128, 48, 26], [206, 116, 66]], [[58, 38, 26], [184, 156, 112], [252, 243, 220]], [[84, 44, 8], [218, 150, 34], [255, 236, 140]]];
const GUN_LOOK = [null,
  { wood: [[36, 16, 8], [122, 62, 30], [190, 116, 66]], metal: [[70, 40, 8], [204, 146, 46], [255, 232, 150]] },
  { wood: [[18, 14, 14], [66, 52, 50], [120, 104, 100]], metal: [[56, 58, 64], [186, 190, 198], [255, 255, 255]] },
  { wood: [[96, 50, 8], [226, 160, 40], [255, 238, 150]], metal: [[70, 40, 8], [214, 152, 40], [255, 240, 170]] }];

function recolourBow(im, frame, tier) {
  if (!tier) return im; const d = Buffer.from(im.data), limbs = LIMBS[frame];
  for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
    const i = (y * im.w + x) * 4; if (d[i + 3] < 30) continue;
    const near = Math.min(...limbs.map((l) => lineDist(x, y, l))); if (near > 13) continue;
    const r = d[i], g = d[i + 1], b = d[i + 2], l = lum(r, g, b);
    if (l > 178 && r - b < 70) continue;            // robe
    if (r - g > 62 && r - b > 62) continue;          // red vest
    if (isSkin(r, g, b) && y > limbs[0].at(-1)[1] - 8 && y < limbs[1][0][1] + 8) continue; // hand
    const c = ramp(BOW_LOOK[tier], (l - 28) / 135); d[i] = c[0]; d[i + 1] = c[1]; d[i + 2] = c[2];
  }
  return { ...im, data: d };
}
const GUNS = { musket1: [[105, 168], [195, 162], [235, 145], [575, 126]], musket2: [[118, 205], [185, 178], [225, 150], [548, 74]], musket3: [[85, 345], [150, 270], [215, 238], [545, 160]] };
function recolourGun(im, frame, tier) {
  if (!tier) return im; const d = Buffer.from(im.data), line = GUNS[frame], look = GUN_LOOK[tier];
  for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
    const i = (y * im.w + x) * 4; if (d[i + 3] < 30) continue;
    const dist = lineDist(x, y, line), lock = x > line[2][0] - 30 && x < line[2][0] + 60; if (dist > (lock ? 34 : 17)) continue;
    const r = d[i], g = d[i + 1], b = d[i + 2], l = lum(r, g, b), sat = Math.max(r, g, b) - Math.min(r, g, b);
    if (l > 205 || (x < line[2][0] - 10 && l > 165)) continue;  // veil and sleeves
    if (isSkin(r, g, b) && r > 150) continue;                    // hands
    if (x < line[1][0] + 5 && frame !== 'musket3') continue;     // forearm wraps
    const metal = sat < 34, c = ramp(metal ? look.metal : look.wood, metal ? (l - 40) / 150 : (l - 25) / 120);
    d[i] = c[0]; d[i + 1] = c[1]; d[i + 2] = c[2];
  }
  return { ...im, data: d };
}

// removes anything thinner than about 2r pixels (robe folds drawn beside the bow)
function open(m, w, h, r) {
  const a = new Uint8Array(w * h), o = new Uint8Array(w * h), disc = [];
  for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y <= r * r + 1) disc.push(y * w + x);
  for (let i = r * w + r; i < m.length - r * w - r; i++) if (m[i] && disc.every((k) => m[i + k])) a[i] = 1;
  for (let i = 0; i < a.length; i++) if (a[i]) for (const k of disc) o[i + k] = 1;
  return o;
}

// the lower half of the bowstring lies on the robe in the painting, so it is
// painted again here, behind the hand and the bow
const cleanString = async (d, w, h, [a, b]) => sharp(d, { raw: { width: w, height: h, channels: 4 } }).composite([{ blend: 'dest-over', input: Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><line x1="${a[0]}" y1="${a[1]}" x2="${b[0]}" y2="${b[1]}" stroke="#5a4436" stroke-width="2.6"/></svg>`) }]).raw().toBuffer();

async function hero() {
  const U = 100 / 850; // game units per painted pixel: the hero is 100 units tall
  const cut = {};
  for (const f of Object.keys(FRAMES)) { const k = await key(RAW + f + '.png', { warm: 0.92 }); cut[f] = take(k, [k.comps[0].id], 4); }
  // walk 2-4: find the sash the same way it was measured on walk 1 (468 px above the soles)
  for (const f of ['walk2', 'walk3', 'walk4']) {
    const im = cut[f], cy = im.h - 4 - 467; let best = 0, cx = 0;
    for (let y = cy - 14; y < cy + 14; y++) { let n = 0, sx = 0; for (let x = 60; x < 330; x++) { const i = (y * im.w + x) * 4, r = im.data[i], g = im.data[i + 1], b = im.data[i + 2]; if (im.data[i + 3] > 200 && r > 45 && r < 120 && g > 28 && g < 80 && b > 12 && b < 65) { n++; sx += x; } } if (n > best) { best = n; cx = sx / n; } }
    FRAMES[f] = [Math.round(cx), cy];
  }
  data.hero = { low: {}, up: {}, unit: U };
  const scale = PX * U; // resize factor for in-game parts
  const put = async (im, name, cx, cy, group, id) => {
    // trim to what is visible
    let x0 = im.w, x1 = 0, y0 = im.h, y1 = 0; for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) if (im.data[(y * im.w + x) * 4 + 3] > 8) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    const t = crop(im, x0, y0, x1, y1), w = Math.round(t.w * scale), h = Math.round(t.h * scale);
    await img(t).resize(w, h, { kernel: 'lanczos3' }).webp({ quality: 92, alphaQuality: 95, effort: 5 }).toFile(OUT + name + '.webp');
    data.hero[group][id] = [x0 - cx, y0 - cy, t.w, t.h].map((v) => +(v * U).toFixed(3));
  };
  for (const f of ['walk1', 'walk2', 'walk3', 'walk4']) {
    const im = cut[f], [cx, cy] = FRAMES[f], m = bodyMask(im, cx, cy), d = Buffer.from(im.data);
    for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) { const i = y * im.w + x; if (!m[i] || (y < cy - 5 && Math.abs(x - cx) > 84) || (y < cy + 30 && Math.abs(x - cx) > 81)) d.fill(0, i * 4, i * 4 + 4); }
    await put({ ...im, data: d }, `hero_low_${f.slice(-1)}`, cx, cy, 'low', f.slice(-1));
  }
  for (const f of ['draw1', 'draw2', 'draw3', 'draw4', 'musket1', 'musket2', 'musket3']) {
    const im = cut[f], [cx, cy] = FRAMES[f], bow = f.startsWith('draw'), m = bodyMask(im, cx, cy), keep = new Uint8Array(im.w * im.h), limb = new Uint8Array(im.w * im.h);
    for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
      const i = y * im.w + x; const u = (x - cx) / 90, edge = cy + 27 * Math.sqrt(Math.max(0, 1 - u * u)) + (Math.abs(u) >= 1 ? 0 : 0);
      let k = y <= edge || (!m[i] && x > cx + 72 && y < cy + 150); // body above the sash, plus the bow hanging beside him
      if (!k && Math.abs(u) >= 1 && y < cy + 60 && x > cx) k = y < cy + 25;               // quiver end at the hip
      if (!k && LIMBS[f] && y > cy) {
        const p = i * 4, r = im.data[p], g = im.data[p + 1], b = im.data[p + 2];
        const near = lineDist(x, y, LIMBS[f][1]), wood = lum(r, g, b) < 150 && r - g < 52 && r < g * 1.75 + 12; // not the cream robe, not the red vest
        if (near <= 20 && wood) limb[i] = 1;
      }
      keep[i] = k ? 1 : 0;
    }
    const solid = open(limb, im.w, im.h, 3); for (let i = 0; i < limb.length; i++) if (solid[i]) keep[i] = 1;
    for (let tier = 0; tier < 4; tier++) {
      const src = bow ? recolourBow(im, f, tier) : recolourGun(im, f, tier), d = Buffer.from(src.data);
      for (let i = 0; i < im.w * im.h; i++) if (!keep[i]) d.fill(0, i * 4, i * 4 + 4);
      if (STRINGS[f]) d.set(await cleanString(d, im.w, im.h, STRINGS[f]));
      await put({ ...im, data: d }, `hero_${f}_${tier}`, cx, cy, 'up', f);
      if (f === 'draw4' || f === 'musket1') await save(src, `home_${bow ? 'bow' : 'musket'}_${tier}`, 230);
    }
  }
  for (const f of ['hit', 'fall', 'down', 'win']) {
    const k = await key(RAW + 'hero_' + f + '.png', { warm: 0.9 }); const im = take(k, [k.comps[0].id], 3);
    if (f === 'down') for (let i = 0; i < im.w * im.h; i++) { const y = (i / im.w) | 0; const r = im.data[i * 4], g = im.data[i * 4 + 1], b = im.data[i * 4 + 2]; if (y > im.h * 0.72 && im.data[i * 4 + 3] < 235 && lum(r, g, b) < 60) im.data[i * 4 + 3] = Math.min(im.data[i * 4 + 3], 90); }
    const units = im.h * 100 / (f === 'win' ? 704 : 700) * (700 / 704); const s = await save(im, 'hero_' + f, units);
    data.sprites['hero_' + f] = [+(units * s.w / s.h).toFixed(2), +units.toFixed(2)];
  }
}

// ---------- enemies ----------
const ENEMY = { scorpion: 50, hyena: 50, ibex: 64, kite: 44, golem: 135, corsair: 76, marine: 96, brute: 108, crow: 40, captain: 140 };
async function enemies() {
  for (const [f, units] of Object.entries(ENEMY)) {
    const k = await key(RAW + f + '.png', { warm: f === 'golem' ? 0.84 : f === 'crow' ? 1 : 0.9 }), im = take(k, [k.comps[0].id], 3), s = await save(im, 'en_' + f, units);
    data.sprites['en_' + f] = [+(units * s.w / s.h).toFixed(2), units];
  }
}

// ---------- props, icons, weapons, effects ----------
const objects = (k, n) => k.comps.slice(0, n).sort((a, b) => a.x0 - b.x0);
async function pieces() {
  const D = { a: [['tower', 150, 0.86], ['arch', 128, 0.86]], b: [['palm', 150, 1], ['tent', 84, 0.9]], c: [['rock', 62, 0.86], ['bush', 44, 1]], d: [['well', 74, 0.88], ['jars', 52, 0.86]] };
  for (const [s, list] of Object.entries(D)) for (let i = 0; i < 2; i++) {
    const [name, units, warm] = list[i], k = await key(RAW + 'props_desert_' + s + '.png', { warm }), im = take(k, [objects(k, 2)[i].id]), r = await save(im, 'prop_' + name, units, 90, 8); data.sprites['prop_' + name] = [+(units * r.w / r.h).toFixed(2), units];
  }
  for (const [name, units, warm] of [['dhow', 140, 0.88], ['tower', 158, 0.9], ['hut', 96, 0.9], ['palm', 150, 0.98], ['crates', 62, 0.88], ['nets', 74, 0.92], ['pearls', 48, 0.94], ['rocks', 44, 0.96]]) {
    const k = await key(RAW + 'pc_' + name + '.png', { warm }), im = take(k, k.comps.filter((c) => c.n > k.comps[0].n * 0.004).map((c) => c.id)), r = await save(im, 'prop_c_' + name, units, 90, 8); data.sprites['prop_c_' + name] = [+(units * r.w / r.h).toFixed(2), units];
  }
  const IC = { a: ['twin', 'pierce', 'burn'], b: ['crit', 'marksman', 'quick'], c: ['sandstorm', 'heavy', 'luck'], d: ['eagle', 'wind', 'coin'], e: ['chest', 'chest_open', 'gift'], f: ['scroll', 'weapon', 'rate'] };
  for (const [s, names] of Object.entries(IC)) {
    const k = await key(RAW + 'ic_' + s + '.png', { warm: 0.93 }), third = k.W / 3;
    for (let i = 0; i < 3; i++) {
      const ids = k.comps.filter((c) => c.n > 25 && Math.min(2, Math.floor((c.x0 + c.x1) / 2 / third)) === i).map((c) => c.id), t = take(k, ids);
      // every icon sits in the middle of the same square
      const side = Math.max(t.w, t.h); await sharp({ create: { width: side, height: side, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite([{ input: await img(t).png().toBuffer(), left: (side - t.w) >> 1, top: (side - t.h) >> 1 }]).png().toBuffer().then((b) => sharp(b).resize(288, 288, { withoutEnlargement: true }).webp({ quality: 92, alphaQuality: 95, effort: 5 }).toFile(OUT + 'ic_' + names[i] + '.webp'));
    }
  }
  for (const [s, base] of [['bow_a', 0], ['bow_b', 2]]) { const k = await key(RAW + 'wp_' + s + '.png', { warm: 0.93 }); const o = objects(k, 2); for (let i = 0; i < 2; i++) await save(take(k, [o[i].id]), 'wp_bow_' + (base + i), 170); }
  for (const [s, base] of [['mus_a', 0], ['mus_b', 2]]) { const k = await key(RAW + 'wp_' + s + '.png', { warm: 0.93 }); const o = k.comps.slice(0, 2).sort((a, b) => a.y0 - b.y0); for (let i = 0; i < 2; i++) await save(take(k, [o[i].id]), 'wp_musket_' + (base + i), 60); }
  const FX = { a: [['flame0', 40], ['flame1', 40]], b: [['flame2', 40], ['flame3', 40]], c: [['muzzle', 46], ['smoke0', 50]], d: [['smoke1', 50], ['dust', 34]], e: [['arrow', 13], ['ball', 12]], f: [['spark', 50], ['hand', 80]] };
  for (const [s, list] of Object.entries(FX)) {
    const crop0 = s === 'c' ? { left: 226, top: 0, width: 1040 - 226, height: 340 } : null, k = await key(RAW + 'fx_' + s + '.png', { warm: 0.93, crop: crop0 });
    const split = s === 'c' ? 330 : k.W / 2;
    for (let i = 0; i < 2; i++) { const ids = k.comps.filter((c) => c.n > 30 && ((c.x0 + c.x1) / 2 >= split ? 1 : 0) === i).map((c) => c.id), [name, units] = list[i], im = take(k, ids), r = await save(im, 'fx_' + name, units); data.sprites['fx_' + name] = [+(units * r.w / r.h).toFixed(2), units]; }
  }
}

// ---------- backgrounds ----------
async function backgrounds() {
  await sharp(RAW + 'bg_desert.png').removeAlpha().webp({ quality: 88, effort: 5 }).toFile(OUT + 'bg_desert.webp');
  for (const n of ['coast', 'home']) {
    const l = sharp(RAW + `bg_${n}_l.png`).removeAlpha(), m = await l.metadata();
    const trim = n === 'coast' ? 0 : 0;
    const joined = await sharp({ create: { width: m.width * 2, height: m.height, channels: 3, background: '#000' } }).composite([{ input: await l.png().toBuffer(), left: 0, top: 0 }, { input: await sharp(RAW + `bg_${n}_r.png`).removeAlpha().png().toBuffer(), left: m.width, top: 0 }]).png().toBuffer();
    await sharp(joined).extract({ left: 6, top: 6, width: m.width * 2 - 12, height: m.height - 12 }).resize(1672).webp({ quality: 88, effort: 5 }).toFile(OUT + `bg_${n}.webp`);
  }
  // painted sand for the ground, mirrored so it repeats without a seam
  const sand = async (file, box, name, mod) => { const a = await sharp(file).removeAlpha().extract(box).modulate(mod).resize(560, 260, { fit: 'fill' }).png().toBuffer(), b = await sharp(a).flop().png().toBuffer(); await sharp({ create: { width: 1120, height: 260, channels: 3, background: '#000' } }).composite([{ input: a, left: 0, top: 0 }, { input: b, left: 560, top: 0 }]).webp({ quality: 86 }).toFile(OUT + name + '.webp'); };
  await sand(RAW + 'bg_home_r.png', { left: 40, top: 905, width: 760, height: 235 }, 'sand_desert', { brightness: 1.08, saturation: 0.82 });
  await sand(RAW + 'bg_coast_l.png', { left: 20, top: 880, width: 860, height: 138 }, 'sand_coast', { brightness: 1.06, saturation: 0.8 });
}

(async () => {
  await Promise.all([hero(), enemies(), pieces(), backgrounds()]);
  const f = (v) => v.map((x) => x.toFixed(2)).join(', ');
  let s = '// Made by tool/art/build.js. Do not edit by hand.\n// Sizes are in game units (the stage is 440 units high).\n\n/// Width and height of each sprite.\nconst Map<String, (double, double)> spriteSize = {\n';
  for (const [k, v] of Object.entries(data.sprites).sort()) s += `  '${k}': (${f(v)}),\n`;
  s += '};\n\n/// Hero parts: left, top, width, height, measured from the middle of his sash.\nconst Map<String, (double, double, double, double)> heroPart = {\n';
  for (const [k, v] of Object.entries(data.hero.low).sort()) s += `  'low_${k}': (${f(v)}),\n`;
  for (const [k, v] of Object.entries(data.hero.up).sort()) s += `  '${k}': (${f(v)}),\n`;
  s += '};\n'; fs.mkdirSync(path.join(ROOT, 'lib', 'core'), { recursive: true }); fs.writeFileSync(path.join(ROOT, 'lib', 'core', 'art_data.g.dart'), s);
  let total = 0; for (const x of fs.readdirSync(OUT)) total += fs.statSync(OUT + x).size; console.log(fs.readdirSync(OUT).length, 'pictures', (total / 1e6).toFixed(2), 'MB', JSON.stringify(FRAMES));
})();
