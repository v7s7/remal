// art/raw (green-screen paintings) -> assets/images (what the game loads)
//                                  -> lib/core/art_data.g.dart (measured sizes and pivots)
// Run: cd tool/art && npm install && npm run build
const path = require('path'), fs = require('fs'), sharp = require('sharp');
const { key, take, crop, img, label } = require('./key');
const { HEROES, WRAP_TIP, cutHero, cutRig, dress } = require('./heroes');
const { twoBarrels, thunder } = require('./guns');
const { giant, noGreen } = require('./giants');
const ROOT = path.join(__dirname, '..', '..'), RAW = path.join(ROOT, 'art', 'raw') + path.sep, OUT = path.join(ROOT, 'assets', 'images') + path.sep;
fs.mkdirSync(OUT, { recursive: true });
fs.copyFileSync(RAW + 'logo.webp', OUT + 'logo.webp'); // the owner's logo, used exactly as it came
const PX = 4.2; // picture pixels per game unit (sharp on big phones and tablets)
const RAW_UNIT = 100 / 850; // game units per pixel of the first archer paintings: he is 100 units tall
const data = { sprites: {}, part: {}, hands: {}, weapons: [], frames: {} };
const heroTall = {}; // game units from his head to his feet, in his large picture

// [margin]: clear pixels around the picture. Android's renderer mixes opposite
// edges of tinted pictures, which draws a thin frame around them without it.
const save = async (im, name, unitsHigh, q = 90, margin = 0) => {
  const s = Math.min(1, unitsHigh * PX / im.h), w = Math.max(1, Math.round(im.w * s)), h = Math.max(1, Math.round(im.h * s));
  let out = img(im).resize(w, h, { kernel: 'lanczos3' });
  if (margin) out = sharp(await out.png().toBuffer()).extend({ top: margin, bottom: margin, left: margin, right: margin, background: { r: 0, g: 0, b: 0, alpha: 0 } });
  await out.webp({ quality: q, alphaQuality: 95, effort: 5 }).toFile(OUT + name + '.webp');
  return { w, h };
};

// ---------- heroes ----------
const lum = (r, g, b) => 0.3 * r + 0.59 * g + 0.11 * b;

// everything that belongs to the body (not to a bow in his hand) below the sash
function bodyMask(im, cx, cy, k) {
  const { data: d, w: W, h: H } = im, a = new Uint8Array(W * H), R = Math.max(2, Math.round(3 * k));
  for (let i = 0; i < W * H; i++) a[i] = d[i * 4 + 3] > 40 ? 1 : 0;
  const er = new Uint8Array(W * H);
  for (let y = R; y < H - R; y++) for (let x = R; x < W - R; x++) {
    if (!a[y * W + x]) continue; let ok = 1;
    for (let j = -R; j <= R && ok; j++) if (!a[(y + j) * W + x] || !a[y * W + x + j]) ok = 0; er[y * W + x] = ok;
  }
  const m = new Uint8Array(W * H), q = [], y0 = Math.round(cy - 42 * k);
  const seed = Math.round(cy + 120 * k) * W + Math.round(cx); m[seed] = 1; q.push(seed);
  while (q.length) { const p = q.pop(), x = p % W, y = (p / W) | 0; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X < 0 || X >= W || Y < y0 || Y >= H) continue; const n = Y * W + X; if (er[n] && !m[n]) { m[n] = 1; q.push(n); } } }
  const g = new Uint8Array(W * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (m[y * W + x]) for (let dy = -R - 1; dy <= R + 1; dy++) for (let dx = -R - 1; dx <= R + 1; dx++) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= y0 && X < W && Y < H) g[Y * W + X] = 1; }
  return g;
}

// the raised or lowered arm on the right: what hangs together with the front hand
function armMask(im, f) {
  const W = im.w, H = im.h, u = 1 / f.unit, half = Math.max(10.6 * u, f.belt / 2 < 13 * u ? f.belt / 2 + u : 12.5 * u), y1 = Math.min(H - 1, Math.round(f.cy + 9 * u)), m = new Uint8Array(W * H), s = Math.round(f.front.y) * W + Math.round(f.front.x), q = [s]; m[s] = 1;
  while (q.length) { const p = q.pop(), x = p % W, y = (p / W) | 0; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy, n = Y * W + X; if (X >= f.cx + (Y > f.cy + 2 * u ? 16.5 * u : half) && Y >= 0 && X < W && Y <= y1 && !m[n] && im.data[n * 4 + 3] > 8) { m[n] = 1; q.push(n); } } }
  return m;
}

async function hero(name) {
  const cut = await cutHero(RAW, name), fix = (v) => +v.toFixed(2), jobs = [];
  // pictures are measured from the sash, in game units
  const put = (im, f, id, k = 1) => {
    let x0 = im.w, x1 = 0, y0 = im.h, y1 = 0; for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) if (im.data[(y * im.w + x) * 4 + 3] > 8) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
    const t = crop(im, x0, y0, x1, y1), s = Math.min(1, PX * f.unit * k), w = Math.round(t.w * s), h = Math.round(t.h * s);
    if (id === 'bow') heroTall[name] = t.h * f.unit;
    data.part[name + '_' + id] = [x0 - f.cx, y0 - f.cy, t.w, t.h].map((v) => fix(v * f.unit));
    for (let o = 0; o < 3; o++) jobs.push(() => img(dress(t, name, o, { x: f.cx - x0, y: f.cy - y0, unit: f.unit, pose: id, gun: /gun|musket/.test(id), wrap: WRAP_TIP[{ bow: 'draw4', gun: 'musket1' }[id] ?? id], hands: [f.front, f.back].filter(Boolean).map((b) => b.box.map((v, i) => (v - (i % 2 ? f.cy : f.cx)) * f.unit)) })).resize(w, h, { kernel: 'lanczos3' }).webp({ quality: k > 1 ? 90 : 91, alphaQuality: 95, effort: 5 }).toFile(OUT + `h_${name}_${o}_${id}.webp`));
  };
  for (const id of ['low1']) {
    const f = cut[id], im = f.im, k = RAW_UNIT / f.unit, m = bodyMask(im, f.cx, f.cy, k), d = Buffer.from(im.data);
    for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) { const i = y * im.w + x, far = Math.abs(x - f.cx) / k; if (!m[i] || y < f.cy - 12 * k || (y < f.cy - 5 * k && far > 84) || (y < f.cy + 30 * k && far > 81) || (name === 'tracker' && y < f.cy + 42 * k && far > 92)) d.fill(0, i * 4, i * 4 + 4); }
    put({ ...im, data: d }, f, id);
  }
  for (const id of ['draw1', 'draw2', 'draw3', 'draw4', 'musket1', 'musket2', 'musket3']) {
    const f = cut[id], im = f.im, u = 1 / f.unit, arm = armMask(im, f), d = Buffer.from(im.data);
    for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
      const i = y * im.w + x, t = (x - f.cx) / (10.6 * u); // the cut is round, so turning never opens a gap
      if (y > f.cy + 3.2 * u * Math.sqrt(Math.max(0, 1 - t * t)) && !arm[i]) d.fill(0, i * 4, i * 4 + 4);
    }
    put({ ...im, data: d }, f, id);
    if (id === 'draw4') put(im, f, 'bow', 9);
    if (id === 'musket1') put(im, f, 'gun', 9);
  }
  put(cut.win.im, cut.win, 'win');
  for (const [id, f] of Object.entries(cut)) {
    const at = (h) => h && [h.x - f.cx, h.y - f.cy].map((v) => fix(v * f.unit)), box = (h) => h && [h.box[0] - f.cx, h.box[1] - f.cy, h.box[2] - f.cx, h.box[3] - f.cy].map((v) => fix(v * f.unit));
    if (f.front) data.hands[name + '_' + id] = [...at(f.front), ...box(f.front), ...(f.back ? [...at(f.back), ...box(f.back)] : [])];
  }
  for (const id of ['hit', 'fall', 'down']) {
    const f = cut[id], im = f.im, units = im.h * f.unit;
    // the soft shadow under him is drawn by the game
    if (id === 'down') for (let i = 0; i < im.w * im.h; i++) { const p = i * 4, y = (i / im.w) | 0; if (y > im.h * 0.72 && im.data[p + 3] < 235 && lum(im.data[p], im.data[p + 1], im.data[p + 2]) < 60) im.data[p + 3] = Math.min(im.data[p + 3], 60); }
    data.sprites[`h_${name}_${id}`] = [fix(im.w * f.unit), fix(units)];
    const s = Math.min(1, PX * f.unit); for (let o = 0; o < 3; o++) jobs.push(() => img(dress(im, name, o, { size: f.unit, pose: id, skip: { hit: (x, y) => y > 0.86, fall: (x, y) => x > 0.79 || (y < 0.17 && x > 0.36), down: (x) => x > 0.87 }[id] })).resize(Math.round(im.w * s), Math.round(im.h * s), { kernel: 'lanczos3' }).webp({ quality: 90, alphaQuality: 95, effort: 5 }).toFile(OUT + `h_${name}_${o}_${id}.webp`));
  }
  await Promise.all(jobs.map((j) => j()));
}

// The arm that shoots is a puppet's: heroes/<name>_rig.webp shows him without it, and beside him its sleeve and its forearm.
// What is measured in them goes to lib/game/arms.g.dart.
async function rigs(names = HEROES.filter((h) => fs.existsSync(RAW + `heroes/${h}_rig.webp`))) {
  const n2 = (a) => a.map((v) => v.toFixed(2)).join(', '), lines = {};
  for (const name of names) {
    const { f, im, parts, scarf, joints } = await cutRig(RAW, name), u = 1 / f.unit, arm = armMask(im, f), d = Buffer.from(im.data), jobs = [], out = [];
    for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
      const t = (x - f.cx) / (10.6 * u);
      // his belt stays with his legs (HeroPainter bends his waist), so nearly all of it belongs to this picture
      if (y > f.cy + (2.2 + Math.sqrt(Math.max(0, 1 - t * t))) * u && !arm[y * im.w + x]) d.fill(0, (y * im.w + x) * 4, (y * im.w + x) * 4 + 4);
    }
    const add = (t, id, x, y, unit, at, hands) => {
      const w = t.w * unit, h = t.h * unit; out.push(`${id}: (${n2([-x * unit, -y * unit, w, h])})`);
      for (let o = 0; o < 3; o++) jobs.push(img(dress(t, name, o, { ...at, unit, pose: 'draw4', wrap: WRAP_TIP.draw4, hands })).resize(Math.round(w * PX), Math.round(h * PX), { kernel: 'lanczos3' }).webp({ quality: 91, alphaQuality: 95, effort: 5 }).toFile(OUT + `h_${name}_${o}_${id}.webp`));
    };
    let y1 = 0; for (let i = 0; i < d.length; i += 4) if (d[i + 3] > 8) y1 = Math.max(y1, (i / 4 / im.w) | 0);
    const box = f.front.box.map((v, i) => (v - (i % 2 ? f.cy : f.cx)) * f.unit);
    add(crop({ ...im, data: d }, 0, 0, im.w - 1, y1 + 2), 'aim', f.cx, f.cy, f.unit, { x: f.cx, y: f.cy, scarf }, [box]);
    for (const p of parts) add(p.im, p.id, p.x, p.y, p.unit, p.at, p.hands);
    await Promise.all(jobs);
    lines[name] = `  '${name}': ArmShape(${out.join(', ')}, front: (${n2([(f.front.x - f.cx) * f.unit, (f.front.y - f.cy) * f.unit])}), hand: (${n2(box)}), ${Object.entries(joints).map(([k, v]) => `${k}: ${Array.isArray(v) ? `(${n2(v)})` : v.toFixed(3)}`).join(', ')}),\n`;
  }
  fs.writeFileSync(path.join(ROOT, 'lib', 'game', 'arms.g.dart'), "// Made by tool/art/build.js (node build.js rigs). Do not edit by hand.\n// In game units, y down. [aim] is measured from his sash, [sleeve] from his shoulder and [fore] from his elbow.\nimport 'arm_shape.dart';\n\nconst Map<String, ArmShape> armShapes = {\n" + names.map((h) => lines[h]).join('') + '};\n');
}

// ---------- weapons ----------
// removes anything thinner than about 2r pixels
function open(m, w, h, r) {
  const a = new Uint8Array(w * h), o = new Uint8Array(w * h), disc = [];
  for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y <= r * r + 1) disc.push(y * w + x);
  for (let i = r * w + r; i < m.length - r * w - r; i++) if (m[i] && disc.every((k) => m[i + k])) a[i] = 1;
  for (let i = 0; i < a.length; i++) if (a[i]) for (const k of disc) o[i + k] = 1;
  return o;
}

async function weapons() {
  // two bows on a sheet; the bow of light shares its sheet with the glass
  for (const [s, base, n] of [['wp_bow_a.png', 0, 2], ['wp_bow_b.png', 2, 2], ['wp_bow_c.png', 8, 2], ['future/bow.webp', 12, 1]]) {
    const k = await key(RAW + s, { warm: 0.93 }), o = objects(k, 2);
    for (let i = 0; i < n; i++) {
      const t = take(k, [o[i].id]), P = 8, W = t.w + 2 * P, H = t.h + 2 * P, d = Buffer.alloc(W * H * 4);
      for (let y = 0; y < t.h; y++) t.data.copy(d, ((y + P) * W + P) * 4, y * t.w * 4, (y + 1) * t.w * 4);
      // the painted string goes away: the game draws a string that can be pulled
      const m = new Uint8Array(W * H); for (let n = 0; n < W * H; n++) m[n] = d[n * 4 + 3] > 60 ? 1 : 0;
      const keep = open(m, W, H, 6), wide = new Uint8Array(keep);
      for (let y = 2; y < H - 2; y++) for (let x = 2; x < W - 2; x++) if (!keep[y * W + x]) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) if (keep[(y + dy) * W + x + dx]) wide[y * W + x] = 1;
      let sx = 0, n = 0, y0 = H, y1 = 0;
      for (let y = Math.round(H * 0.3); y < H * 0.7; y++) for (let x = 0; x < W * 0.5; x++) if (m[y * W + x] && !wide[y * W + x]) { sx += x; n++; }
      sx = Math.round(sx / n); for (let y = 0; y < H; y++) if (m[y * W + sx] && !wide[y * W + sx]) { y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      let gx = 0, g = 0; for (let x = 0; x < W; x++) if (wide[(H >> 1) * W + x]) { gx += x; g++; }
      for (let q = 0; q < W * H; q++) if (!wide[q]) d.fill(0, q * 4, q * 4 + 4);
      await save({ data: d, w: W, h: H }, 'wp_' + (base + i), 170);
      await save({ data: d, w: W, h: H }, 'wb_' + (base + i), 71); // small, for the run: bending cannot shrink a picture smoothly
      data.weapons[base + i] = [W / H, gx / g / W, sx / W, y0 / H, y1 / H].map((v) => +v.toFixed(4));
    }
  }
  for (const [s, base] of [['mus_a', 4], ['mus_b', 6]]) {
    const k = await key(RAW + 'wp_' + s + '.png', { warm: 0.93 }), o = k.comps.slice(0, 2).sort((a, b) => a.y0 - b.y0);
    // the last two guns are made from the second and the third one
    const guns = [0, 1].map((i) => [base + i, take(k, [o[i].id])]);
    guns.push(base === 4 ? [10, twoBarrels(guns[1][1])] : [11, thunder(guns[0][1])]);
    for (const [id, t] of guns) {
      const col = (f) => { const x = Math.round(t.w * f); let a = t.h, b = 0; for (let y = 0; y < t.h; y++) if (t.data[(y * t.w + x) * 4 + 3] > 120) { a = Math.min(a, y); b = Math.max(b, y); } return [a, b]; };
      await save(t, 'wp_' + id, 60);
      const [a1] = col(0.5), [a2] = col(0.78), [g0, g1] = col(0.185), [m0, m1] = col(0.985), [, f1] = col(0.6);
      // width to height, tilt of the barrel, wrist, muzzle, underside of the barrel
      data.weapons[id] = [t.w / t.h, Math.atan2(a1 - a2, t.w * 0.28), (g0 + g1) / 2 / t.h, (m0 + m1) / 2 / t.h, f1 / t.h].map((v) => +v.toFixed(4));
    }
  }
}

// ---------- enemies ----------
// Every sheet: columns, rows, and what stands in each cell with its height in units.
const FOES = {
  animals: [3, 2, 0.93, ['hyena', 50], ['ibex', 64], ['jackal', 44], ['wolf', 58], ['bear', 82]],
  birds: [3, 2, 0.93, ['crow', 40], ['kite', 44], ['vulture', 48], ['falcon0', 44], ['falcon1', 44]],
  corsairs: [3, 1, 0.9, ['corsair', 76], ['marine', 96], ['captain', 140]],
  golem: [1, 1, 0.84, ['golem', 135]],
  jumpers: [3, 1, 0.93, ['locust', 46], ['crab', 50], ['baboon', 62]],
  animals2: [3, 2, 0.93, ['viper', 38], ['jerboa', 54], ['dhabb', 40], ['owl', 56], ['mongoose', 35], ['stork', 54]],
  animals3: [3, 2, 0.93, ['caracal', 54], ['bull', 84], ['oryx', 98], ['beetle', 46], ['porcupine', 60], ['porcupine_ball', 54]],
  men2: [3, 1, 'edge', ['raider', 82], ['slinger', 104], ['bearer', 126]], // the slinger is made again by slinger()
  riders: [2, 1, 0.93, ['rider', 136], ['smith', 112]],
  kings: [2, 1, 'edge', ['king_dhabb', 122], ['king_leopard', 120]],
  men3: [2, 1, 0.93, ['fixer', 108], ['sentinel', 104]],
};
async function enemies() {
  const add = async (im, name, units, margin) => { const s = await save(im, name, units, 90, margin); data.sprites[name] = [+(units * s.w / s.h).toFixed(2), units]; };
  const s = await key(RAW + 'scorpion.png', { warm: 0.9 }); await add(take(s, [s.comps[0].id], 3), 'en_scorpion', 50);
  for (const [sheet, [cols, rows, warm, ...list]] of Object.entries(FOES)) {
    const k = await key(RAW + `foes/${sheet}.webp`, { warm }), cell = (c) => Math.floor((c.y0 + c.y1) / 2 / k.H * rows) * cols + Math.floor((c.x0 + c.x1) / 2 / k.W * cols);
    for (const [i, [name, units]] of list.entries()) await add(take(k, [k.comps.find((c) => cell(c) === i).id], 3), (name.startsWith('falcon') ? 'fx_' : 'en_') + name, units);
  }
  { // the volcano fills the right side of his sheet, an eagle and a stone man stand on the left
    const k = await key(RAW + 'foes/lava.webp', { warm: 0.93 }), [big, ...rest] = k.comps.slice(0, 3); rest.sort((a, b) => a.y0 - b.y0);
    await add(take(k, [big.id], 3), 'en_volcano', 158); await add(take(k, [rest[0].id], 3), 'en_eagle', 62); await add(take(k, [rest[1].id], 3), 'en_basalt', 84);
  }
  { // the machines. The painted discs of the rotors go: the game turns them
    const k = await key(RAW + 'foes/machines.webp', { warm: 0.93 }), at = (c) => (c.y0 + c.y1 > k.H ? 3 : 0) + Math.floor((c.x0 + c.x1) / 2 / k.W * 3), one = (i) => k.comps.find((c) => c.n > 9000 && at(c) === i);
    const l = one(3), hubs = [0.2, 0.8].map((f) => l.x0 + f * (l.x1 - l.x0));
    for (let y = l.y0 - 6; y < l.y0 + 70; y++) for (let x = l.x0 - 6; x <= l.x1 + 6; x++) {
      const far = Math.min(...hubs.map((h) => Math.abs(x - h)));
      if (Math.abs(x - (l.x0 + l.x1) / 2) > 60 && (far > 36 && (x < hubs[0] || x > hubs[1]) || far > 15 && y < l.y0 + 46)) k.out[(y * k.W + x) * 4 + 3] = 0;
    }
    const clean = label(k), of = (i) => take(clean, [clean.comps.find((c) => c.n > 9000 && at(c) === i).id], 3);
    for (const [i, name, units] of [[0, 'en_fennec', 44], [1, 'en_gazelle', 80], [2, 'en_camel', 108], [3, 'en_lantern', 64], [4, 'en_hawk', 104], [5, 'fx_light', 30]]) await add(of(i), name, units);
  }
  { // the lion twice, on the same canvas, so that only his mane changes
    const k = await key(RAW + 'foes/lion.webp', { warm: 0.93 }), two = objects(k, 2), W = Math.max(...two.map((c) => c.x1 - c.x0)) + 7, H = Math.max(...two.map((c) => c.y1 - c.y0)) + 7;
    for (const [i, name] of ['en_lion', 'en_lion_shut'].entries()) {
      const t = take(k, [two[i].id], 3), d = Buffer.alloc(W * H * 4);
      for (let y = 0; y < t.h; y++) t.data.copy(d, ((y + H - t.h) * W + W - t.w) * 4, y * t.w * 4, (y + 1) * t.w * 4);
      await add({ data: d, w: W, h: H }, name, 138);
    }
  }
  const quarter = (k, c) => ((c.y0 + c.y1) / 2 > k.H / 2 ? 2 : 0) + ((c.x0 + c.x1) / 2 > k.W / 2 ? 1 : 0), one = (k, q) => take(k, [k.comps.find((c) => quarter(k, c) === q).id]);
  const help = await key(RAW + 'mountain/companions.webp', { warm: 0.95 });
  await add(one(help, 2), 'fx_net', 60); await add(one(help, 3), 'fx_boulder', 40);
  const men = await key(RAW + 'mountain/men.webp', { warm: 'edge' }), two = objects(men, 2), chief = take(men, [two[0].id]);
  await add(noGreen(take(men, [two[1].id])), 'en_brute', 108);
  // the chief's boulder is a picture of its own, so he can throw it
  const { w, h, data: d } = chief, rock = new Uint8Array(w * h), skin = new Uint8Array(w * h);
  for (let y = 0; y < h * 0.24; y++) for (let x = 0; x < w; x++) { const p = (y * w + x) * 4; if (d[p + 3] > 60 && d[p] - d[p + 2] > 45 && d[p] > 90) skin[y * w + x] = 1; }
  for (let y = 0; y < h * 0.24; y++) for (let x = 0; x < w; x++) {
    let hand = false; for (let dy = -7; dy <= 7 && !hand; dy += 1) for (let dx = -7; dx <= 7; dx++) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && skin[Y * w + X]) { hand = true; break; } }
    if (!hand) rock[y * w + x] = 1;
  }
  for (let y = 0; y < h * 0.24; y++) for (let x = 0; x < w; x++) if (rock[y * w + x] && ((x / w - 0.482) / 0.185) ** 2 + ((y / h - 0.094) / 0.107) ** 2 < 1) d[(y * w + x) * 4 + 3] = 0;
  const bare = label({ out: d, W: w, H: h }), body = take(bare, [bare.comps[0].id]);
  await add(body, 'en_chief', 152);
}

// ---------- props, icons, weapons, effects ----------
// the painted sand under a prop took some green from the screen at its edge
function sandy(k) {
  const { out: d, W, H } = k, clear = (x, y) => x < 0 || y < 0 || x >= W || y >= H || d[(y * W + x) * 4 + 3] < 40, R = 9;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const p = (y * W + x) * 4, r = d[p], g = d[p + 1], b = d[p + 2];
    if (d[p + 3] < 8 || r < 140 || g < r * 0.86 || b > g * 0.93) continue;
    let near = false; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]]) for (let n = 1; n <= R && !near; n++) near = clear(x + dx * n, y + dy * n);
    if (near) { d[p] = Math.min(255, r * 1.04); d[p + 1] = r * 0.87; d[p + 2] = Math.min(b, r * 0.68); }
  }
}

const objects = (k, n) => k.comps.slice(0, n).sort((a, b) => a.x0 - b.x0);
// every icon sits in the middle of the same square
const square = async (t, name) => { const side = Math.max(t.w, t.h), b = await sharp({ create: { width: side, height: side, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite([{ input: await img(t).png().toBuffer(), left: (side - t.w) >> 1, top: (side - t.h) >> 1 }]).png().toBuffer(); await sharp(b).resize(288, 288, { withoutEnlargement: true }).webp({ quality: 92, alphaQuality: 95, effort: 5 }).toFile(OUT + 'ic_' + name + '.webp'); };
async function pieces() {
  const D = { a: [['tower', 150, 0.86], ['arch', 128, 0.86]], b: [['palm', 150, 1], ['tent', 84, 0.9]], c: [['rock', 62, 0.86], ['bush', 44, 1]], d: [['well', 74, 0.88], ['jars', 52, 0.86]] };
  for (const [s, list] of Object.entries(D)) for (let i = 0; i < 2; i++) {
    const [name, units, warm] = list[i], k = await key(RAW + 'props_desert_' + s + '.png', { warm }), im = take(k, [objects(k, 2)[i].id]), r = await save(im, 'prop_' + name, units, 90, 8); data.sprites['prop_' + name] = [+(units * r.w / r.h).toFixed(2), units];
  }
  for (const [name, units, warm] of [['dhow', 140, 0.88], ['tower', 158, 0.9], ['hut', 96, 0.9], ['palm', 150, 0.98], ['crates', 62, 0.88], ['nets', 74, 0.92], ['pearls', 48, 0.94], ['rocks', 44, 0.96]]) {
    const k = await key(RAW + 'pc_' + name + '.png', { warm }), im = take(k, k.comps.filter((c) => c.n > k.comps[0].n * 0.004).map((c) => c.id)), r = await save(im, 'prop_c_' + name, units, 90, 8); data.sprites['prop_c_' + name] = [+(units * r.w / r.h).toFixed(2), units];
  }
  const cell = (k, c) => ((c.y0 + c.y1) / 2 > k.H / 2 ? 4 : 0) + Math.floor((c.x0 + c.x1) / 2 / (k.W / 4));
  for (const [world, letter, warm, list] of [
    ['mountain', 'm', 'edge', [['tower', 158], ['house', 118], ['juniper', 104], ['tree', 96], ['rocks', 58], ['bush', 40], ['hives', 56], ['wall', 50]]],
    ['night', 'n', 0.98, [['tower', 150], ['tent', 88], ['ghaf', 128], ['arch', 118], ['meteor', 62], ['shrub', 54], ['saddle', 62], ['rocks', 64]]],
    ['dhofar', 'd', 'edge', [['tower', 140], ['hut', 104], ['luban', 106], ['palm', 152], ['falls', 92], ['fern', 52], ['baskets', 58], ['wall', 48]]],
    ['harrat', 'h', 0.95, [['tower', 152], ['forge', 112], ['acacia', 122], ['columns', 112], ['lava', 64], ['bush', 50], ['cart', 66], ['wall', 46]]],
    ['future', 'f', 0.95, [['tower', 158], ['house', 122], ['palm', 138], ['solar', 126], ['fountain', 54], ['planter', 62], ['dhow', 118], ['wall', 62]]],
  ]) {
    const m = await key(RAW + world + '/props.webp', { warm });
    if (world === 'future') sandy(m);
    for (const [q, [name, units]] of list.entries()) {
      const im = take(m, m.comps.filter((c) => c.n > 200 && cell(m, c) === q).map((c) => c.id)), id = `prop_${letter}_${name}`, r = await save(im, id, units, 90, 8); data.sprites[id] = [+(units * r.w / r.h).toFixed(2), units];
    }
  }
  const more = await key(RAW + 'icons_new.webp', { warm: 0.95 });
  const framed = async (t) => { // the road gets the same ink line as the other icons
    const x = 4, y = 14, w = t.w - 8, h = t.h - 22, r = 34, svg = (body) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${body}</svg>`);
    const b = await sharp(await img(t).flatten({ background: '#f2c98a' }).extract({ left: x, top: y, width: w, height: h }).png().toBuffer()).composite([{ input: svg(`<rect width="${w}" height="${h}" rx="${r}"/>`), blend: 'dest-in' }, { input: svg(`<rect x="6" y="6" width="${w - 12}" height="${h - 12}" rx="${r - 6}" fill="none" stroke="#3A1D0E" stroke-width="11"/>`) }]).ensureAlpha().raw().toBuffer();
    return { data: b, w, h };
  };
  for (const [q, name] of ['tent', 'lock', 'road', 'shield', 'trade', 'clothes', 'medal', 'glove'].entries()) { const t = take(more, more.comps.filter((c) => c.n > 60 && cell(more, c) === q).map((c) => c.id)); await square(name === 'road' ? await framed(t) : t, name); }
  const last = await key(RAW + 'icons_new2.webp', { warm: 0.95 }), six = (c) => ((c.y0 + c.y1) / 2 > last.H / 2 ? 3 : 0) + Math.floor((c.x0 + c.x1) / 2 / (last.W / 3));
  const prick = objects(await key(RAW + 'thorns.webp', { warm: 0.95 }), 2), bush = await key(RAW + 'thorns.webp', { warm: 0.95 });
  await square(take(bush, [prick[0].id]), 'thorns'); { const im = take(bush, [prick[1].id]), r = await save(im, 'fx_thorns', 40); data.sprites.fx_thorns = [+(40 * r.w / r.h).toFixed(2), 40]; }
  for (const [q, name] of ['eagle', 'crit', 'bow', 'net', 'spyglass', 'journey'].entries()) await square(take(last, last.comps.filter((c) => c.n > 60 && six(c) === q).map((c) => c.id)), name);
  // what he wears, one sheet for every world, and what it is made of
  const cellOf = (k, cols, rows) => (c) => Math.floor((c.y0 + c.y1) / 2 / k.H * rows) * cols + Math.floor((c.x0 + c.x1) / 2 / k.W * cols);
  for (const [sheet, cols, names] of [
    ...['traveller', 'diver', 'guard', 'night', 'trader', 'smith', 'inventor'].map((n, w) => [n, 3, [0, 1, 2, 3, 4, 5].map((i) => 'gear' + (w * 6 + i))]),
    ['stuff', 4, ['stuff0', 'stuff1', 'stuff2', 'buckler', 'star', 'map', 'bag', 'book']],
    ['stuff2', 3, ['stuff3', 'stuff4', 'stuff5', null, 'track', 'flag']],
  ]) {
    const k = await key(RAW + `gear/${sheet}.webp`, { warm: 0.95 }), at = cellOf(k, cols, 2);
    for (const [q, name] of names.entries()) if (name) await square(take(k, k.comps.filter((c) => c.n > 60 && at(c) === q).map((c) => c.id)), name);
  }
  { const k = await key(RAW + 'future/bow.webp', { warm: 0.93 }); await square(take(k, [objects(k, 2)[1].id]), 'stuff6'); }
  await hound();
  const IC = { a: ['twin', 'pierce', null], b: [null, 'marksman', 'quick'], c: ['sandstorm', 'heavy', 'gold'], d: [null, 'wind', 'coin'], e: ['chest', 'chest_open', 'gift'], f: ['scroll', 'weapon', 'rate'] };
  for (const [s, names] of Object.entries(IC)) {
    const k = await key(RAW + 'ic_' + s + '.png', { warm: 0.93 }), third = k.W / 3;
    for (let i = 0; i < 3; i++) {
      if (!names[i]) continue; // replaced by newer paintings
      const ids = k.comps.filter((c) => c.n > 25 && Math.min(2, Math.floor((c.x0 + c.x1) / 2 / third)) === i).map((c) => c.id), t = take(k, ids);
      await square(t, names[i]); // every icon sits in the middle of the same square
    }
  }
  const FX = { c: [['muzzle', 46], ['smoke0', 50]], d: [['smoke1', 50], ['dust', 34]], e: [['arrow', 13], ['ball', 12]], f: [['spark', 50], ['hand', 80]] };
  for (const [s, list] of Object.entries(FX)) {
    const crop0 = s === 'c' ? { left: 226, top: 0, width: 1040 - 226, height: 340 } : null, k = await key(RAW + 'fx_' + s + '.png', { warm: 0.93, crop: crop0 });
    const split = s === 'c' ? 330 : k.W / 2;
    for (let i = 0; i < 2; i++) { const ids = k.comps.filter((c) => c.n > 30 && ((c.x0 + c.x1) / 2 >= split ? 1 : 0) === i).map((c) => c.id), [name, units] = list[i], im = take(k, ids), r = await save(im, 'fx_' + name, units); data.sprites['fx_' + name] = [+(units * r.w / r.h).toFixed(2), units]; }
  }
}

// ---------- the hunter's Saluki ----------
// It is painted running stretched out, running gathered, and standing. In a run only the standing one is used, turned
// round like every enemy: its legs move on their own (rig.dart). The gathered one is on the cards, all of it is the icon.
async function hound() {
  const k = await key(RAW + 'foes/saluki.webp', { warm: 0.95 }), dogs = objects(k, 3).map((c) => take(k, [c.id], 3)), tall = dogs[2].h;
  const units = 40 * dogs[1].h / tall, r = await save(dogs[1], 'fx_hound1', units); data.sprites.fx_hound1 = [+(units * r.w / r.h).toFixed(2), +units.toFixed(2)];
  const b = await img(dogs[2]).flop().raw().toBuffer(), w = await save({ data: b, w: dogs[2].w, h: dogs[2].h }, 'en_hound', 40); data.sprites.en_hound = [+(40 * w.w / w.h).toFixed(2), 40];
  return data.sprites;
}

// The slinger twice, on the same canvas. For the run without his sling: the game turns it, with a stone as large as the one that
// flies (`Slinger` in lib/game/slinger.dart). For the enemy book whole, and there his stones are repainted that large too: they were
// four times smaller. Places are measured on the painting, 229 by 437.
const STONE = 20; // width in units, `stoneW` in lib/game/slinger.dart
async function slinger() {
  const men = await key(RAW + 'foes/men2.webp', { warm: 'edge' }), t = take(men, [objects(men, 3)[1].id], 3), k = t.w / 229, UNIT = 437 / 104;
  const help = await key(RAW + 'mountain/companions.webp', { warm: 0.95 });
  const rock = take(help, [help.comps.find((c) => (c.y0 + c.y1) / 2 > help.H / 2 && (c.x0 + c.x1) / 2 > help.W / 2).id]);
  const whole = { data: Buffer.from(t.data), w: t.w, h: t.h }, bare = { data: Buffer.from(t.data), w: t.w, h: t.h };
  const lay = async (on, x, y, wide, turn, free = () => true) => {
    const { data: d, info } = await sharp(await img(rock).resize({ width: Math.round(wide * k) }).png().toBuffer()).rotate(turn, { background: { r: 0, g: 0, b: 0, alpha: 0 } }).raw().toBuffer({ resolveWithObject: true });
    for (let j = 0; j < info.height; j++) for (let i = 0; i < info.width; i++) {
      const X = Math.round(x * k - info.width / 2) + i, Y = Math.round(y * k - info.height / 2) + j, q = (j * info.width + i) * 4, a = d[q + 3] / 255;
      if (a === 0 || X < 0 || Y < 0 || X >= on.w || Y >= on.h || !free(X / k, Y / k)) continue;
      const p = (Y * on.w + X) * 4, b = on.data[p + 3] / 255, sum = a + b * (1 - a);
      for (let c = 0; c < 3; c++) on.data[p + c] = (d[q + c] * a + on.data[p + c] * b * (1 - a)) / sum;
      on.data[p + 3] = sum * 255;
    }
  };
  // the front rim of his bag stays in front of the stones
  const rim = (x, y) => y < 251 + 8.5 * Math.max(0, 1 - ((x - 150) / 25) ** 2);
  for (const on of [whole, bare]) { await lay(on, 165, 238, 44, 80, rim); await lay(on, 142, 239, 48, 0, rim); }
  await lay(whole, 187, 38, STONE * UNIT, 0);
  const strap = 'M157 9 C 212 10 222 58 150 33', line = (c, w) => `<path d="${strap}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round"/>`;
  whole.data = await img(whole).composite([{ input: Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${t.w}" height="${t.h}" viewBox="0 0 ${t.w / k} ${t.h / k}">${line('#3A1D0E', 11)}${line('#9A6B3C', 6.5)}</svg>`) }]).raw().toBuffer();
  for (let y = 0; y < bare.h; y++) for (let x = 0; x < bare.w; x++) if (y / k < 59.5 || (y / k < 66 && x / k > 46.5)) bare.data[(y * bare.w + x) * 4 + 3] = 0;
  for (const [name, im] of [['en_slinger', whole], ['en_slinger_bare', bare]]) { const s = await save(im, name, 104); data.sprites[name] = [+(104 * s.w / s.h).toFixed(2), 104]; }
  return data.sprites;
}

// The six giants that share the body of a smaller one, in colours of their own: `en_big_<id>`, exactly as large as `en_<id>`.
async function giants() {
  const add = async (im, id, units) => { const s = await save(giant(im, id), 'en_big_' + id, units); data.sprites['en_big_' + id] = [+(units * s.w / s.h).toFixed(2), units]; };
  for (const [sheet, ids] of [['animals', ['ibex', 'bear']], ['animals2', ['viper']], ['animals3', ['bull']]]) {
    const [cols, rows, warm, ...list] = FOES[sheet], k = await key(RAW + `foes/${sheet}.webp`, { warm }), cell = (c) => Math.floor((c.y0 + c.y1) / 2 / k.H * rows) * cols + Math.floor((c.x0 + c.x1) / 2 / k.W * cols);
    for (const id of ids) { const i = list.findIndex(([n]) => n === id); await add(take(k, [k.comps.find((c) => cell(c) === i).id], 3), id, list[i][1]); }
  }
  const lava = await key(RAW + 'foes/lava.webp', { warm: 0.93 }); await add(take(lava, [lava.comps.slice(1, 3).sort((a, b) => a.y0 - b.y0)[1].id], 3), 'basalt', 84);
  const men = await key(RAW + 'mountain/men.webp', { warm: 'edge' }); await add(noGreen(take(men, [objects(men, 2)[1].id])), 'brute', 108);
}

// What is left when armour breaks: `en_<id>_broken`, on the same canvas, painted over the originals. The eagle loses his helmet for
// good, because his head is where he is weak. Places are measured on the paintings as they are in the game.
async function armour() {
  const INK = '#1C110D', svg = (t, W, H, body) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${t.w}" height="${t.h}" viewBox="0 0 ${W} ${H}" stroke-linejoin="round" stroke-linecap="round">${body}</svg>`);
  const lay = async (t, layers) => ({ ...t, data: await img(t).composite(layers).raw().toBuffer() });
  const path = (d, fill, stroke = 'none', w = 0) => `<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${w}"/>`;
  const add = async (t, name, units) => { const o = await save(t, name, units); data.sprites[name] = [+(units * o.w / o.h).toFixed(2), units]; };

  const riders = await key(RAW + 'foes/riders.webp', { warm: 0.93 }), smith = take(riders, [objects(riders, 2)[1].id], 3);
  { // the middle of the shield stays on his arm
    const top = '10 203 30 196 38 176 50 187 62 158 75 178 90 160 99 184 113 170 122 194 137 180 146 200 157 196', low = '153 250 139 268 129 248 113 276 100 257 86 290 71 264 59 298 46 270 33 286 25 262 6 268';
    const edge = (line, end) => (line === top ? line.replace(/^\S+ \S+/, end) : line.replace(/\S+ \S+$/, end));
    const gone = `M100 58 60 66 32 92 18 130 8 206 ${top} 163 150 168 96 152 74Z M4 268 ${low.split(' ').reduce((a, v, i, l) => (i % 2 ? a : [`${v} ${l[i + 1]}`, ...a]), []).join(' ')} 148 300 142 333 92 377 80 400 38 396 0 372 0 350Z`;
    const under = path('M178 82C152 82 137 100 127 130L98 186 86 220 134 238 160 196 174 130Z', '#3B3A39', INK, 5) + path('M146 106C134 122 130 140 122 158M160 120C150 140 146 160 136 176M168 92C158 92 150 98 146 106', 'none', '#262423', 3) + path('M152 98C140 110 136 124 130 140', 'none', '#565453', 2.5)
      + path('M156 326 124 346 96 380 108 396 152 384Z', '#3A3837', INK, 4);
    const t = await lay(await lay(smith, [{ input: svg(smith, 401, 470, path(gone, '#000')), blend: 'dest-out' }]), [{ input: svg(smith, 401, 470, under), blend: 'dest-over' }]);
    await add(await lay(t, [{ input: svg(smith, 401, 470, path(`M${edge(top, '15 202')}`, 'none', INK, 6) + path(`M${edge(low, '16 263')}`, 'none', INK, 6) + path(`M${edge(top, '15 202')}`, 'none', '#A79C8D', 1.6) + path('M75 178 80 186M99 184 104 196M71 264 74 254M129 248 124 240', 'none', INK, 3)) }]), 'en_smith_broken', 112);
  }

  const animals = await key(RAW + 'foes/animals3.webp', { warm: 0.93 }), beetle = take(animals, [animals.comps.find((c) => Math.floor((c.y0 + c.y1) / 2 / animals.H * 2) * 3 + Math.floor((c.x0 + c.x1) / 2 / animals.W * 3) === 3).id], 3);
  { // two holes in the shell, and under them the soft back
    const holes = ['M172 14 188 27 205 20 214 37 233 39 227 54 240 67 219 69 208 58 192 67 186 49 168 47 178 32Z', 'M94 33 107 41 121 36 123 52 112 60 104 50 91 54 98 43Z'], cracks = 'M168 47 157 54 149 50 139 60M219 69 223 82M233 39 247 45 255 61M172 14 163 24 150 22M91 54 83 58 81 68M121 36 128 30M192 67 188 80';
    await add(await lay(beetle, [{ input: svg(beetle, 298, 193, holes.map((h) => path(h, '#7F6448', INK, 3.6)).join('') + path('M187 33C196 40 210 42 222 45M192 43C202 50 214 54 226 60M199 28C202 32 206 35 210 37M103 44C107 48 112 50 118 47', 'none', '#A88A63', 2) + path('M190 38C200 46 212 48 224 52', 'none', '#4F3B2A', 1.8) + path(cracks, 'none', INK, 3.4) + path(cracks, 'none', '#6D625C', 0.9)) }]), 'en_beetle_broken', 46);
  }

  const lava = await key(RAW + 'foes/lava.webp', { warm: 0.93 }), eagle = take(lava, [lava.comps.slice(1, 3).sort((a, b) => a.y0 - b.y0)[0].id], 3);
  // feathers come from his own thigh and wing
  const patch = async (id, x, y, w, h, grow, turn = 0, dark = 1) => {
    const k = eagle.w / 246, buf = await img(eagle).extract({ left: Math.round(x * k), top: Math.round(y * k), width: Math.round(w * k), height: Math.round(h * k) }).modulate({ brightness: dark }).flatten({ background: '#4B2C1E' }).png().toBuffer();
    const at = (X, Y, a, c) => `<image href="data:image/png;base64,${buf.toString('base64')}" width="${w}" height="${h}" transform="translate(${X} ${Y}) scale(${a} ${c})"/>`;
    // mirrored tiles, so that no seam shows
    return `<pattern id="${id}" width="${2 * w}" height="${2 * h}" patternUnits="userSpaceOnUse" patternTransform="rotate(${turn}) scale(${grow})">${at(0, 0, 1, 1)}${at(2 * w, 0, -1, 1)}${at(0, 2 * h, 1, -1)}${at(2 * w, 2 * h, -1, -1)}</pattern>`;
  };
  const defs = `<defs>${await patch('soft', 111, 207, 27, 25, 1, 12)}${await patch('wing', 128, 146, 30, 30, 0.9, -8, 0.9)}</defs>`;
  const hood = 'M23 152C32 152 46 156 58 160', studs = [[29, 152.5], [37, 154], [45, 156.2], [53, 158.4]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="1.5" fill="#E8B54A" stroke="${INK}" stroke-width="0.6"/>`).join('');
  const head = path('M47 126 53 143 72 160 90 152 86 140 76 128 60 121Z', 'url(#wing)') + path('M47 125 53 143', 'none', INK, 3) + path('M24 151C33 143 44 137 56 137 70 137 79 147 79 163L62 170 52 160Z', 'url(#soft)', INK, 3) + path(hood, 'none', INK, 6.4) + path(hood, 'none', '#74391F', 4) + studs;
  const bare = await lay(await lay(eagle, [{ input: svg(eagle, 246, 260, path('M18 150 34 124 47 125 53 143 40 148 24 156Z', '#000')), blend: 'dest-out' }]), [{ input: svg(eagle, 246, 260, defs + head) }]);
  await add(bare, 'en_eagle', 62);
  // the round clasp stays, with a torn piece of the plate
  const hole = '<mask id="keep"><rect width="246" height="260" fill="#fff"/><circle cx="105.5" cy="173.5" r="10.6" fill="#000"/><path d="M95 181 109 184 107 203 101 194 96 201 91 190Z" fill="#000"/></mask>';
  const torn = `<g mask="url(#keep)">${path('M58 186 62 202 80 213 95 221 106 208 109 184 110 152 104 146 86 150 80 160 88 176C83 190 72 197 58 186Z', 'url(#soft)', INK, 2.6)}</g>` + path('M95 181 91 190 96 201 101 194 107 203 109 184', 'none', INK, 2.4)
    + path('M131 176 137 186 131 194 141 199 153 205 148 186Z', 'url(#wing)') + path('M131 177 137 186 131 195', 'none', INK, 3) + path('M99 167 104 174 101 181M104 174 112 171', 'none', INK, 1.8);
  await add(await lay(bare, [{ input: svg(eagle, 246, 260, defs + hole + torn) }]), 'en_eagle_broken', 62);
  return data.sprites;
}

// ---------- pictures for the profile ----------
// sheets of squares: people from Gemini, all others from ChatGPT
// every head has the same size in its circle. [view]: the middle and the side of the square to cut, in parts of the
// tile; past the edge the rays of the background go on
async function faces() {
  const sheets = {
    animals: [3, { falcon: [0.49, 0.5, 1], saluki: [0.52, 0.47, 1.06], camel: [0.46, 0.455, 1.09], oryx: [0.42, 0.5, 1], wolf: [0.45, 0.45, 1.1], leopard: [0.455, 0.455, 1.09] }],
    others: [2, { fennec: [0.49, 0.45, 1.12], horse: [0.44, 0.45, 1.12], golem: [0.46, 0.38, 0.92], lion: [0.46, 0.52, 1.04] }],
    people: [3, { captain: [0.52, 0.5, 1], diver: [0.5, 0.5, 1], smith: [0.52, 0.45, 0.9], nightwalker: [0.52, 0.49, 1], incense: [0.52, 0.49, 0.98], sentinel: [0.52, 0.49, 0.94] }],
    bishts: [3, { bisht: [0.5, 0.48, 1], royal: [0.5, 0.48, 1], coffee: [0.53, 0.48, 1], dune: [0.5, 0.49, 1], astronaut: [0.49, 0.49, 1.02], racer: [0.53, 0.49, 1] }],
    riders: [3, { gamer: [0.5, 0.47, 1], fan: [0.51, 0.48, 1], helmet: null, hawker: [0.47, 0.49, 1.02], goldguard: [0.51, 0.48, 1], stallion: [0.6, 0.5, 0.85] }],
    driver: [1, { driver: [0.5, 0.42, 0.88] }], // before, he was the helmet alone (now nobody's), and did not fit beside the others
  };
  for (const [sheet, [cols, names]] of Object.entries(sheets)) {
    const list = Object.entries(names), { data: d, info: { width, height } } = await sharp(RAW + `avatars/${sheet}.webp`).removeAlpha().raw().toBuffer({ resolveWithObject: true });
    const w = width / cols, h = height / (list.length / cols), S = 768, rim = 0.012;
    for (const [i, [name, view]] of list.entries()) {
      if (!view) continue; const [cx, cy, side] = view;
      const out = Buffer.alloc(S * S * 3), ox = (i % cols) * w, oy = Math.floor(i / cols) * h;
      for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
        let u = cx + ((x + 0.5) / S - 0.5) * side - 0.5, v = cy + ((y + 0.5) / S - 0.5) * side - 0.5;
        const over = Math.max(Math.abs(u), Math.abs(v)) / (0.5 - rim); if (over > 1) { u /= over; v /= over; }
        const px = ox + (u + 0.5) * w - 0.5, py = oy + (v + 0.5) * h - 0.5, x0 = Math.floor(px), y0 = Math.floor(py), fx = px - x0, fy = py - y0, a = (y0 * width + x0) * 3;
        for (let k = 0; k < 3; k++) out[(y * S + x) * 3 + k] = (d[a + k] * (1 - fx) + d[a + 3 + k] * fx) * (1 - fy) + (d[a + width * 3 + k] * (1 - fx) + d[a + width * 3 + 3 + k] * fx) * fy;
      }
      await sharp(out, { raw: { width: S, height: S, channels: 3 } }).resize(256, 256, { kernel: 'lanczos3' }).webp({ quality: 88, effort: 6 }).toFile(OUT + `av_${name}.webp`);
    }
  }
}

// ---------- profiles ----------
// the head of every hero in every outfit, cut from his large picture, and the
// owner's frames that go around it
async function profiles() {
  const view = 33, side = 168; // game units and picture pixels
  // alone, without the heroes, it takes their size from the last whole build
  const last = fs.readFileSync(path.join(ROOT, 'lib', 'core', 'art_data.g.dart'), 'utf8');
  for (const name of HEROES) heroTall[name] ??= +last.match(new RegExp(`'${name}_bow': \\(([^)]*)\\)`))[1].split(',')[3];
  for (const name of HEROES) {
    for (let o = 0; o < 3; o++) {
      const file = OUT + `h_${name}_${o}_bow.webp`, { data: d, info: { width: w, height: h } } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
      const u = h / heroTall[name], row = (y) => { let a = w, b = 0; for (let x = 0; x < w * 0.72; x++) if (d[(y * w + x) * 4 + 3] > 128) { a = Math.min(a, x); b = Math.max(b, x); } return [a, b]; };
      // the middle of his head, a little below its top
      const spans = []; for (let y = Math.round(5 * u); y < 9 * u; y++) spans.push(row(y)); const mid = spans.reduce((t, [a, b]) => t + (a + b) / 2, 0) / spans.length;
      const box = { left: Math.round(mid - view * u / 2), top: 0, width: Math.round(view * u), height: Math.round((view - 2.4) * u) };
      const l = Math.max(0, -box.left), piece = await sharp(file).extract({ left: Math.max(0, box.left), top: 0, width: Math.min(w - Math.max(0, box.left), box.width - l), height: box.height }).png().toBuffer();
      const full = await sharp({ create: { width: box.width, height: Math.round(view * u), channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite([{ input: piece, left: l, top: Math.round(2.4 * u) }]).png().toBuffer();
      await sharp(full).resize(side, side, { kernel: 'lanczos3' }).webp({ quality: 90, alphaQuality: 95, effort: 5 }).toFile(OUT + `av_${name}_${o}.webp`);
    }
  }
  for (const name of ['shemagh', 'silk', 'shal']) {
    const { data: d, info: { width: w, height: h } } = await sharp(RAW + `frames/${name}.png`).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    const clear = (x, y) => d[(y * w + x) * 4 + 3] < 128, far = (x, y, dx, dy) => { while (x > 0 && y > 0 && x < w - 1 && y < h - 1 && clear(x, y)) { x += dx; y += dy; } return dx ? x : y; };
    let x0 = w, x1 = 0, y0 = h, y1 = 0; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (d[(y * w + x) * 4 + 3] > 8) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
    // the round hole: from its middle to the left, right, up and down
    let cx = w >> 1, cy = h >> 1, r = 0; for (let i = 0; i < 4; i++) { const a = far(cx, cy, -1, 0), b = far(cx, cy, 1, 0); cx = Math.round((a + b) / 2); const t = far(cx, cy, 0, -1), q = far(cx, cy, 0, 1); cy = Math.round((t + q) / 2); r = (b - a + q - t) / 4; }
    const tw = x1 - x0 + 1, th = y1 - y0 + 1, s = 240 / Math.max(tw, th);
    data.frames[name] = [tw / r, th / r, (cx - x0) / r, (cy - y0) / r];
    await sharp(RAW + `frames/${name}.png`).extract({ left: x0, top: y0, width: tw, height: th }).resize(Math.round(tw * s), Math.round(th * s), { kernel: 'lanczos3' }).webp({ quality: 88, alphaQuality: 95, effort: 5 }).toFile(OUT + `fr_${name}.webp`);
  }
}

// ---------- backgrounds ----------
async function backgrounds() {
  await sharp(RAW + 'bg_desert.png').removeAlpha().webp({ quality: 88, effort: 5 }).toFile(OUT + 'bg_desert.webp');
  const wide = {};
  for (const n of ['coast', 'home']) {
    const l = sharp(RAW + `bg_${n}_l.png`).removeAlpha(), m = await l.metadata();
    wide[n] = await sharp({ create: { width: m.width * 2, height: m.height, channels: 3, background: '#000' } }).composite([{ input: await l.png().toBuffer(), left: 0, top: 0 }, { input: await sharp(RAW + `bg_${n}_r.png`).removeAlpha().png().toBuffer(), left: m.width, top: 0 }]).png().toBuffer();
    await sharp(wide[n]).extract({ left: 6, top: 6, width: m.width * 2 - 12, height: m.height - 12 }).resize(1672).webp({ quality: 88, effort: 5 }).toFile(OUT + `bg_${n}.webp`);
  }
  for (const n of ['mountain', 'night', 'dhofar', 'harrat', 'future']) await sharp(RAW + n + '/bg.webp').removeAlpha().webp({ quality: 88, effort: 5 }).toFile(OUT + `bg_${n}.webp`);
  // the ground, cut from the paintings. Nothing is mirrored, because a mirror
  // makes a pattern: the light is evened out from side to side, and the end is
  // blended into the beginning
  const sand = async (file, box, name, mod) => {
    const w = 1400, h = 260, soft = 220, full = { width: w + soft, height: h, channels: 3 };
    const a = await sharp(file).removeAlpha().extract(box).modulate(mod).resize(full.width, h, { fit: 'fill' }).raw().toBuffer();
    const small = await sharp(a, { raw: full }).resize(9, 5, { fit: 'fill' }).png().toBuffer();
    const light = await sharp(small).resize(full.width, h, { fit: 'fill', kernel: 'cubic' }).removeAlpha().raw().toBuffer();
    const out = Buffer.alloc(w * h * 3);
    for (let y = 0; y < h; y++) for (let z = 0; z < 3; z++) {
      let mean = 0; for (let x = 0; x < full.width; x++) mean += light[(y * full.width + x) * 3 + z] / full.width;
      const at = (x) => { const i = (y * full.width + x) * 3 + z; return a[i] + 0.9 * (mean - light[i]); };
      for (let x = 0; x < w; x++) {
        const t = Math.min(1, x / soft), k = t * t * (3 - 2 * t);
        out[(y * w + x) * 3 + z] = Math.max(0, Math.min(255, Math.round(k < 1 ? at(x) * k + at(w + x) * (1 - k) : at(x))));
      }
    }
    await sharp(out, { raw: { width: w, height: h, channels: 3 } }).webp({ quality: 86 }).toFile(OUT + name + '.webp');
  };
  await sand(wide.home, { left: 720, top: 905, width: 1170, height: 245 }, 'sand_desert', { brightness: 1.08, saturation: 0.82 });
  await sand(RAW + 'mountain/bg.webp', { left: 0, top: 850, width: 1620, height: 160 }, 'sand_mountain', { brightness: 1.05, saturation: 0.85 });
  await sand(RAW + 'night/bg.webp', { left: 0, top: 880, width: 1536, height: 140 }, 'sand_night', { brightness: 1.05, saturation: 0.85 });
  await sand(RAW + 'dhofar/bg.webp', { left: 0, top: 790, width: 1536, height: 150 }, 'sand_dhofar', { brightness: 1.02, saturation: 0.8 });
  await sand(RAW + 'harrat/bg.webp', { left: 0, top: 800, width: 1536, height: 150 }, 'sand_harrat', { brightness: 1.1, saturation: 0.8 });
  await sand(wide.home, { left: 640, top: 905, width: 1170, height: 245 }, 'sand_future', { brightness: 1.3, saturation: 0.72, hue: 14 });
  await sand(wide.coast, { left: 10, top: 893, width: 1230, height: 125 }, 'sand_coast', { brightness: 1.06, saturation: 0.8 });
}

// ---------- what he does himself in a run ----------
// The jar, the magpie with its purse, the spear, and the signs of the seven big strikes. The painting of the post is short: the
// plain part of its wood is drawn out until it is as high as the jar hangs (`jarHigh` in balance.dart).
async function action() {
  const put = async (im, name, units) => { const r = await save(im, name, units); data.sprites[name] = [+(units * r.w / r.h).toFixed(2), +units.toFixed(2)]; };
  const k = await key(RAW + 'action/props.webp', { warm: 0.93 }), at = (c) => ((c.y0 + c.y1) / 2 > k.H / 2 ? 3 : 0) + Math.floor((c.x0 + c.x1) / 2 / (k.W / 3));
  const all = objects(k, 6).sort((a, b) => at(a) - at(b)).map((c) => take(k, [c.id], 3)), [jar, up, down, purse, spear, post] = all;
  await put(jar, 'fx_jar', 62); await put(up, 'fx_thief0', 62); await put(down, 'fx_thief1', 62 * down.h / up.h); await put(purse, 'fx_purse', 34); await put(spear, 'fx_spear', 196 * spear.h / spear.w);
  const from = Math.round(post.h * 0.67), to = Math.round(post.h * 0.73), more = Math.round(post.h * 243 / 92 - post.h), cut = (y0, y1) => img(crop(post, 0, y0, post.w - 1, y1 - 1)).png().toBuffer();
  const pole = await sharp(await cut(from, to)).resize(post.w, to - from + more, { fit: 'fill', kernel: 'cubic' }).png().toBuffer();
  const whole = await sharp({ create: { width: post.w, height: post.h + more, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite([{ input: await cut(0, from), left: 0, top: 0 }, { input: pole, left: 0, top: from }, { input: await cut(to, post.h), left: 0, top: to + more }]).raw().toBuffer();
  const long = { w: post.w, h: post.h + more, data: whole };
  await put(long, 'fx_post', 243);
  // the cloud of spice is the smoke in red
  for (const [i, tint] of [[0, [226, 92, 34]], [1, [196, 52, 26]]]) {
    const { data: d, info } = await sharp(OUT + 'fx_smoke' + i + '.webp').ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    for (let p = 0; p < d.length; p += 4) { const l = Math.min(1.15, (d[p] * 0.3 + d[p + 1] * 0.59 + d[p + 2] * 0.11) / 205); for (let z = 0; z < 3; z++) d[p + z] = Math.min(255, tint[z] * l + 14); }
    await sharp(d, { raw: { width: info.width, height: info.height, channels: 4 } }).webp({ quality: 88, alphaQuality: 92, effort: 5 }).toFile(OUT + 'fx_spice' + i + '.webp'); data.sprites['fx_spice' + i] = [+(50 * info.width / info.height).toFixed(2), 50];
  }
  const s = await key(RAW + 'action/strikes.webp', { warm: 0.84 }), low = (c) => (c.y0 + c.y1) / 2 > s.H / 2, names = ['rain', 'falcons', 'net', 'push', 'spear', 'pack', 'focus'];
  // small strokes beside a sign belong to it
  const cell = (c) => (low(c) ? 4 + Math.min(2, Math.floor((c.x0 + c.x1) / 2 / s.W * 3)) : Math.min(3, Math.floor((c.x0 + c.x1) / 2 / s.W * 4)));
  for (const [i, name] of names.entries()) await square(take(s, s.comps.filter((c) => c.n > 60 && cell(c) === i).map((c) => c.id), 3), 'strike_' + name);
  // with a gun the rain is one of balls, on the same lines as the arrows of its sign
  const ball = await sharp(OUT + 'fx_ball.webp').resize({ width: 168 }).rotate(57, { background: { r: 0, g: 0, b: 0, alpha: 0 } }).png().toBuffer(), m = await sharp(ball).metadata();
  const rain = [[88, 78], [190, 66], [78, 196], [182, 190]].map(([x, y]) => ({ input: ball, left: Math.round(x + 8 - m.width / 2), top: Math.round(y + 12 - m.height / 2) }));
  await sharp({ create: { width: 288, height: 288, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(rain).webp({ quality: 88, alphaQuality: 92, effort: 5 }).toFile(OUT + 'ic_strike_rain_gun.webp');
}

(async () => {
  const only = process.argv[2]?.split(','); // rebuilds the pictures of some heroes only, or one group such as 'faces'
  if (only) { await Promise.all(only.map((n) => (HEROES.includes(n) ? hero(n) : { enemies, pieces, weapons, backgrounds, faces, profiles, hound, slinger, armour, giants, action, rigs }[n]()))); return; }
  // old pictures that nothing makes any more must not stay in the app
  for (const f of fs.readdirSync(OUT)) if (f.endsWith('.webp') && f !== 'logo.webp') fs.unlinkSync(OUT + f);
  await Promise.all([...HEROES.map(hero), weapons(), enemies(), pieces(), backgrounds(), faces()]);
  await profiles(); await slinger(); await armour(); await giants(); await action(); await rigs();
  const f = (v) => v.map((x) => x.toFixed(2)).join(', ');
  let s = '// Made by tool/art/build.js. Do not edit by hand.\n// Sizes are in game units (the stage is 440 units high).\n\n/// Width and height of each sprite.\nconst Map<String, (double, double)> spriteSize = {\n';
  for (const [k, v] of Object.entries(data.sprites).sort()) s += `  '${k}': (${f(v)}),\n`;
  s += '};\n\n/// Hero parts: left, top, width, height, measured from the middle of his sash.\nconst Map<String, (double, double, double, double)> heroPart = {\n';
  for (const [k, v] of Object.entries(data.part).sort()) s += `  '${k}': (${f(v)}),\n`;
  s += '};\n\n/// Hands, measured from the sash: the middle of the front hand and the box around\n/// it (left, top, right, bottom), then the same for the hand on the string.\nconst Map<String, List<double>> heroHands = {\n';
  for (const [k, v] of Object.entries(data.hands).sort()) s += `  '${k}': [${f(v)}],\n`;
  s += '};\n\n/// Bows: width / height, then as shares of the picture: grip, string, top\n/// and bottom of the string. Guns: width / height, tilt of the barrel, then\n/// heights of the wrist, the muzzle and the underside of the barrel.\nconst List<List<double>> weaponShape = [\n';
  for (const v of data.weapons) s += `  [${v.map((x) => x.toFixed(4)).join(', ')}],\n`;
  s += '];\n\n/// The frames around a profile: width, height, and the middle of the hole, all\n/// measured in the size of the hole (its radius is 1).\nconst Map<String, (double, double, double, double)> frameShape = {\n';
  for (const [k, v] of Object.entries(data.frames)) s += `  '${k}': (${v.map((x) => x.toFixed(4)).join(', ')}),\n`;
  s += '};\n';
  fs.mkdirSync(path.join(ROOT, 'lib', 'core'), { recursive: true }); fs.writeFileSync(path.join(ROOT, 'lib', 'core', 'art_data.g.dart'), s);
  let total = 0; for (const x of fs.readdirSync(OUT)) total += fs.statSync(OUT + x).size; console.log(fs.readdirSync(OUT).length, 'pictures', (total / 1e6).toFixed(2), 'MB');
})();
