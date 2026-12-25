// The flags of the countries as cloth: `node flags.js` in tool/art writes one picture
// for every line of lib/core/lands.dart from art/raw/flags into assets/flags.
// The raw ones are the plain national flags (public domain). Flags that carry holy
// words or the name of God are drawn here without them: this is a game.
const fs = require('fs'), path = require('path'), sharp = require('sharp');
const root = path.join(__dirname, '..', '..'), raw = path.join(root, 'art/raw/flags'), out = path.join(root, 'assets/flags');

const leaf = (x, y, bend, w) => { const l = Math.hypot(x, y), nx = -y / l, ny = x / l, m = [x * .5 + nx * bend, y * .5 + ny * bend]; return `M0 0Q${m[0] + nx * w} ${m[1] + ny * w} ${x} ${y}Q${m[0] - nx * w} ${m[1] - ny * w} 0 0Z`; };
const leaves = [[-66, 26, 24, 8], [-68, -10, 20, 8.5], [-48, -42, 13, 8.5], [-18, -58, 6, 8], [-40, 44, 20, 7]];
const palm = (cx, cy, s, c) => `<g transform="translate(${cx} ${cy}) scale(${s})" fill="${c}"><path d="M-4.5 -2Q-3 36 -9 74L9 74Q3 36 4.5 -2Z"/>${leaves.flatMap(([x, y, b, w]) => [leaf(x, y, b, w), leaf(-x, y, -b, w)]).map((d) => `<path d="${d}"/>`).join('')}<circle cx="-7" cy="7" r="5"/><circle cx="7" cy="7" r="5"/></g>`;
const sword = (cx, cy, s, flip, c) => `<g transform="translate(${cx} ${cy}) scale(${flip * s} ${s})"><path d="M-74 -20Q-20 34 62 20L64 27Q-28 48 -80 -16Z" fill="${c}"/><path d="M58 12L68 34" stroke="${c}" stroke-width="7" stroke-linecap="round"/><path d="M66 24Q80 26 86 16" fill="none" stroke="${c}" stroke-width="8" stroke-linecap="round"/></g>`;
const svg = (body) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="960" height="640" viewBox="0 0 480 320">${body}</svg>`);
const rows = (...c) => c.map((f, i) => `<rect y="${i * 320 / c.length}" width="480" height="${320 / c.length + 1}" fill="${f}"/>`).join('');
const own = {
  sa: svg(`${rows('#00613A')}${palm(240, 118, 1.26, '#FFD25E')}${sword(240, 226, 1.1, 1, '#FFD25E')}${sword(240, 226, 1.1, -1, '#FFD25E')}`),
  iq: svg(`${rows('#CE1126', '#FFF', '#000')}${palm(240, 151, .7, '#007A3D')}`),
  ir: svg(rows('#239F40', '#FFF', '#DA0000')),
  af: svg('<rect width="161" height="320" fill="#000"/><rect x="160" width="161" height="320" fill="#D32011"/><rect x="320" width="160" height="320" fill="#007A36"/>'),
  bn: svg('<rect width="480" height="320" fill="#F7E017"/><path d="M0 0L480 172V252L0 80Z" fill="#FFF"/><path d="M0 80L480 252V320L0 148Z" fill="#000"/>'),
};
// flags twice as wide as high: their sign stands at the pole, so the free end is cut and not the whole squeezed
const left = new Set('jo my ph us om sd ps km dj cu uz tm au nz fj tv zw mz bs tl vu ss lr to ws'.split(' ')), middle = new Set('ly ca me mk xk hr rs md kz kg by ba et er pg az tj mn'.split(' '));

const W = 400, H = 288, FW = 358, FH = 238, A = 10.5, T = 9, RAD = 18, SS = 2;
const turn = (u) => 2 * Math.PI * (u / FW) * 1.05 + .5;

async function flag(id) {
  const from = own[id] ? sharp(own[id]) : sharp(path.join(raw, id + '.png')), cut = left.has(id) ? 'left' : middle.has(id) ? 'centre' : null;
  const data = await from.flatten({ background: '#fff' }).resize(FW * SS, FH * SS, { fit: cut ? 'cover' : 'fill', position: cut ?? 'centre', kernel: 'lanczos3' }).removeAlpha().raw().toBuffer();
  const w = W * SS, h = H * SS, px = Buffer.alloc(w * h * 4), mx = (W - FW) / 2, my = (H - FH) / 2;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const u = (x + .5) / SS - mx, v = (y + .5) / SS - my - A * Math.sin(turn(u));
    const dx = Math.max(RAD - u, u - (FW - RAD), 0), dy = Math.max(RAD - v, v - (FH - RAD), 0);
    const d = dx > 0 && dy > 0 ? Math.hypot(dx, dy) - RAD : Math.max(-u, u - FW, -v, v - FH), o = (y * w + x) * 4;
    if (d > T) continue;
    let r = 58, g = 29, b = 14; // the ink of the game
    if (d <= 0) {
      const at = (n, max) => Math.min(max - 1, Math.max(0, Math.floor(n * SS))), i = (at(v, FH * SS) * FW * SS + at(u, FW * SS)) * 3, s = Math.cos(turn(u));
      const k = (s > 0 ? 1 - .2 * s : 1) * (.86 + .14 * Math.min(1, -d / 7)), light = s < 0 ? -s * .2 : 0, low = Math.max(0, v / FH - .6) * .22;
      // a cream light on the folds and a warm shade below, so white and black stay soft
      const mix = (c, to, warm, lift) => { c *= k; c += (to - c) * light; c *= 1 - low * warm; return lift + c * (1 - lift / 255); };
      r = mix(data[i], 255, 1, 20); g = mix(data[i + 1], 246, 1.1, 14); b = mix(data[i + 2], 228, 1.2, 12);
    }
    px[o] = r; px[o + 1] = g; px[o + 2] = b; px[o + 3] = 255;
  }
  await sharp(px, { raw: { width: w, height: h, channels: 4 } }).resize(W, H, { kernel: 'lanczos3' }).webp({ quality: 82, alphaQuality: 90 }).toFile(path.join(out, id + '.webp'));
}

(async () => {
  const ids = [...fs.readFileSync(path.join(root, 'lib/core/lands.dart'), 'utf8').matchAll(/^([a-z]{2})\|/gm)].map((m) => m[1]);
  fs.mkdirSync(out, { recursive: true });
  for (let i = 0; i < ids.length; i += 8) await Promise.all(ids.slice(i, i + 8).map(flag));
  console.log(ids.length, 'flags', ids.reduce((n, id) => n + fs.statSync(path.join(out, id + '.webp')).size, 0) >> 10, 'KB');
})();
