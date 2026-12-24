// Sounds synthesised in code, for the moments no recording fits yet (bow,
// musket, wind, the long thuds). The sounds named in real.js come from real
// recordings and are left alone here. Run: node tool/sfx/make.js
const fs = require('fs'), path = require('path'), R = 32000, OUT = path.join(__dirname, '..', '..', 'assets', 'sfx');
let seed = 7; const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647) * 2 - 1;
const buf = (s) => new Float32Array(Math.round(s * R));
const add = (a, b, at = 0, g = 1) => { const o = Math.round(at * R); for (let i = 0; i < b.length && i + o < a.length; i++) a[i + o] += b[i] * g; return a; };
const env = (b, atk, dec) => { for (let i = 0; i < b.length; i++) { const t = i / R; b[i] *= Math.min(1, t / atk) * Math.exp(-t / dec); } return b; };
const noise = (s) => buf(s).map(rnd);
const lp = (b, f) => { const k = 1 - Math.exp(-2 * Math.PI * f / R); let y = 0; return b.map((x) => (y += k * (x - y))); };
const hp = (b, f) => { const l = lp(b, f); return b.map((x, i) => x - l[i]); };
const sweepLp = (b, f0, f1) => { let y = 0; const n = b.length; return b.map((x, i) => { const f = f0 * Math.pow(f1 / f0, i / n); y += (1 - Math.exp(-2 * Math.PI * f / R)) * (x - y); return y; }); };
const sine = (s, f0, f1 = f0) => { let p = 0; const n = Math.round(s * R); return buf(s).map((_, i) => { p += 2 * Math.PI * (f0 * Math.pow(f1 / f0, i / n)) / R; return Math.sin(p); }); };
// plucked nylon string (Karplus-Strong with a soft pick)
const pluck = (f, s, bright = 0.5) => { const N = Math.round(R / f), d = lp(noise(N / R), 900 + 3200 * bright), o = buf(s); let mean = 0; for (const v of d) mean += v / N; const l = Array.from(d, (v) => v - mean); for (let i = 0; i < o.length; i++) { const k = i % N, v = l[k]; o[i] = v; l[k] = 0.9965 * (0.5 * v + 0.5 * l[(k + 1) % N]); } const body = lp(o, 2600); return o.map((v, i) => v * 0.55 + body[i] * 0.8); };
const bell = (s, f, parts, dec) => { const o = buf(s); for (const [r, g] of parts) add(o, env(sine(s, f * r), 0.002, dec / Math.sqrt(r)), 0, g); return o; };
const room = (b, g = 0.22) => { const o = new Float32Array(b.length + Math.round(0.35 * R)); o.set(b); for (const [t, k] of [[0.029, 0.7], [0.041, 0.55], [0.067, 0.42], [0.093, 0.3], [0.131, 0.2]]) add(o, lp(b, 3000), t, g * k); return o; };
const REAL = new Set(require('./real.js').names);
const write = (name, b, peak = 0.8) => { if (REAL.has(name)) return; let m = 0; for (const v of b) m = Math.max(m, Math.abs(v)); const n = b.length, o = Buffer.alloc(44 + n * 2); o.write('RIFF', 0); o.writeUInt32LE(36 + n * 2, 4); o.write('WAVEfmt ', 8); o.writeUInt32LE(16, 16); o.writeUInt16LE(1, 20); o.writeUInt16LE(1, 22); o.writeUInt32LE(R, 24); o.writeUInt32LE(R * 2, 28); o.writeUInt16LE(2, 32); o.writeUInt16LE(16, 34); o.write('data', 36); o.writeUInt32LE(n * 2, 40); const f = Math.min(400, n >> 2); for (let i = 0; i < n; i++) { const fade = i > n - f ? (n - i) / f : 1; o.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(b[i] / m * peak * fade * 32767))), 44 + i * 2); } fs.writeFileSync(path.join(OUT, name + '.wav'), o); };
fs.mkdirSync(OUT, { recursive: true });

for (let i = 1; i <= 3; i++) { const o = buf(0.4); add(o, env(pluck(92 + i * 9, 0.4, 0.9), 0.001, 0.09), 0, 1); add(o, env(hp(sweepLp(noise(0.28), 5200 - i * 500, 900), 500), 0.012, 0.07), 0.01, 0.75); add(o, env(sine(0.12, 190, 90), 0.001, 0.03), 0, 0.5); write('bow_release' + i, o, 0.6); }
{ const o = buf(0.42); for (let t = 0; t < 0.38; t += 0.02 + 0.012 * Math.abs(rnd())) add(o, env(hp(lp(noise(0.03), 1700 + 1500 * t), 350), 0.001, 0.007), t, 0.3 + t); write('bow_draw', o, 0.26); }
{ const o = buf(0.12); add(o, env(lp(noise(0.05), 3400), 0.0005, 0.006), 0, 1); add(o, env(sine(0.08, 820, 610), 0.0005, 0.014), 0.004, 0.5); write('bow_nock', o, 0.3); }
{ const o = buf(0.26); add(o, env(hp(lp(noise(0.22), 4200), 900), 0.05, 0.06), 0, 0.8); add(o, env(sine(0.06, 1250, 980), 0.001, 0.012), 0.12, 0.3); add(o, env(sine(0.06, 1010, 820), 0.001, 0.012), 0.16, 0.22); write('bow_quiver', o, 0.24); }
for (let i = 1; i <= 2; i++) { const o = buf(0.9); add(o, env(noise(0.3), 0.0004, 0.022), 0, 1.4); add(o, env(sweepLp(noise(0.9), 3200, 130), 0.001, 0.17), 0, 2.6); add(o, env(sine(0.5, 120 + 12 * i, 38), 0.001, 0.13), 0, 1.3); write('musket_shot' + i, room(o, 0.4), 0.85); }
for (const [n, a, b] of [['pump_back', 1500, 2300], ['pump_fwd', 2300, 1500]]) { const o = buf(0.24); add(o, env(hp(sweepLp(noise(0.16), a * 1.6, b * 1.6), 500), 0.02, 0.06), 0, 0.6); add(o, env(lp(noise(0.05), 3000), 0.0005, 0.008), 0.13, 1.2); add(o, bell(0.1, b, [[1, 0.3], [2.7, 0.2]], 0.02), 0.13, 0.8); write(n, o, 0.4); }
// No melodies and no instruments: the owner wants no music. Moments like a win
// are told with things of this world: wood, stone, cloth, metal and wind.
const thud = (f, s = 0.4, soft = 700) => { const o = buf(s); add(o, env(sine(s, f, f * 0.5), 0.001, s * 0.22), 0, 1.2); add(o, env(lp(noise(s), soft), 0.0006, s * 0.09), 0, 2.2); return o; };
const knock = (f) => { const o = buf(0.16); add(o, env(sine(0.14, f, f * 0.86), 0.0005, 0.02), 0, 1); add(o, env(sine(0.1, f * 2.3, f * 2.1), 0.0005, 0.009), 0, 0.5); add(o, env(lp(noise(0.05), 2600), 0.0004, 0.005), 0, 1.1); return o; };
const gust = (s, lo, hi, peakAt = 0.5) => { const n = hp(noise(s), 250); let y = 0; for (let i = 0; i < n.length; i++) { const k = i / n.length, up = k < peakAt ? k / peakAt : (1 - k) / (1 - peakAt), f = lo + (hi - lo) * up; y += (1 - Math.exp(-2 * Math.PI * f / R)) * (n[i] - y); n[i] = y * up * up; } return n; };
const ring = (f, s, dec) => bell(s, f, [[1, 0.5], [2.76, 0.4], [5.4, 0.25], [8.9, 0.12]], dec);
{ const o = buf(0.9); add(o, gust(0.34, 500, 3600, 0.75), 0, 1.6); add(o, gust(0.4, 700, 5200, 0.7), 0.16, 1.9); add(o, ring(2050, 0.5, 0.1), 0.42, 0.7); add(o, env(hp(noise(0.05), 2500), 0.0004, 0.006), 0.42, 1); write('levelup', room(o), 0.6); }
{ const o = buf(0.3); add(o, env(hp(lp(noise(0.12), 4200), 500), 0.004, 0.025), 0, 1.4); add(o, knock(520), 0.05, 1); write('pick', o, 0.45); }
{ const o = buf(0.8); for (let i = 0; i < 9; i++) add(o, env(hp(lp(noise(0.05), 5200), 1400), 0.002, 0.012), 0.02 + i * 0.026 + 0.01 * Math.abs(rnd()), 0.4 + 0.3 * Math.abs(rnd())); add(o, thud(150, 0.3, 1200), 0.36, 1.1); write('mission', room(o), 0.55); }
{ const o = buf(2.2); for (const [t, g] of [[0, 1], [0.26, 0.9], [0.52, 1], [0.65, 0.8], [0.78, 1.25]]) { add(o, thud(118, 0.4, 900), t, g); add(o, knock(260), t, g * 0.8); } add(o, gust(1, 400, 3400, 0.4), 0.7, 1.2); write('win', room(o, 0.3), 0.85); }
{ const o = buf(1.9); add(o, thud(96, 0.5, 500), 0, 1.2); add(o, thud(70, 0.6, 380), 0.3, 1.4); add(o, gust(1.5, 180, 1100, 0.35), 0.35, 1.1); write('gameover', room(o, 0.3), 0.65); }
{ const o = buf(2.2); for (const [t, g] of [[0, 1], [0.7, 1.25]]) { add(o, thud(58, 0.9, 260), t, 1.7 * g); add(o, env(sweepLp(noise(0.8), 900, 60), 0.002, 0.2), t, 1.6 * g); } add(o, gust(1.4, 120, 700, 0.5), 0.5, 0.9); write('boss', room(o, 0.35), 0.9); }
{ const o = buf(0.42); add(o, gust(0.4, 350, 3800, 0.55), 0, 1); write('whoosh', o, 0.5); }
{ const o = buf(0.7); for (let i = 0; i < 26; i++) add(o, env(lp(noise(0.05), 900 + 1500 * Math.abs(rnd())), 0.001, 0.012), i * 0.024 + 0.01 * Math.abs(rnd()), 0.3 + 0.5 * Math.abs(rnd())); write('grit', o, 0.45); }
{ const o = buf(0.8); add(o, thud(130, 0.4, 1600), 0, 1.4); for (let i = 0; i < 14; i++) add(o, env(lp(noise(0.06), 1400 + 2200 * Math.abs(rnd())), 0.0006, 0.013), 0.04 + 0.5 * Math.abs(rnd()), 0.5 * Math.abs(rnd()) + 0.2); write('rock', room(o), 0.75); }
{ const o = buf(0.7); for (const t of [0, 0.17, 0.34]) add(o, knock(340), t, 1); write('knock', room(o), 0.6); }
{ const o = buf(1.3); add(o, env(sweepLp(noise(1.3), 1800, 70), 0.002, 0.3), 0, 3); add(o, env(sine(0.9, 90, 30), 0.001, 0.25), 0, 1.4); write('explosion', o, 0.8); }
const coin = (f) => bell(0.32, f, [[1, 0.6], [1.98, 0.45], [2.94, 0.35], [4.3, 0.15]], 0.07);
write('coin', coin(2350), 0.35); { const o = buf(0.9); let t = 0; for (let i = 0; i < 9; i++) { add(o, coin(1900 + 900 * Math.abs(rnd())), t, 0.5 + 0.5 * Math.abs(rnd())); t += 0.035 + 0.05 * Math.abs(rnd()); } write('coins', o, 0.5); write('upgrade_income', o, 0.5); }
{ const o = buf(1.3); for (const t of [0, 0.2, 0.4]) { add(o, bell(0.5, 1180, [[1, 0.5], [2.41, 0.5], [3.9, 0.3], [5.6, 0.2]], 0.07), t, 1); add(o, env(lp(noise(0.06), 2600), 0.0005, 0.009), t, 1.6); } add(o, bell(0.8, 2760, [[1, 0.5], [1.52, 0.35], [2.31, 0.25]], 0.3), 0.5, 0.7); write('upgrade_weapon', o, 0.6); }
{ const o = buf(0.6); for (const t of [0, 0.19]) { const n = hp(noise(0.3), 400); let y = 0; for (let i = 0; i < n.length; i++) { const k = i / n.length, f = 500 + 3800 * Math.sin(Math.PI * k); y += (1 - Math.exp(-2 * Math.PI * f / R)) * (n[i] - y); n[i] = y * Math.sin(Math.PI * k); } add(o, n, t, 1); } write('upgrade_rate', o, 0.5); }
{ const o = buf(0.09); add(o, env(sine(0.09, 720, 520), 0.001, 0.016), 0, 1); add(o, env(lp(noise(0.03), 2500), 0.0005, 0.004), 0, 0.5); write('tap', o, 0.3); }
// a hit that a shield takes, a shield that breaks, and a jumper that lands
{ const o = buf(0.36); add(o, ring(940, 0.34, 0.045), 0, 1.3); add(o, env(hp(lp(noise(0.06), 5200), 900), 0.0004, 0.008), 0, 1.5); add(o, env(sine(0.14, 230, 170), 0.0006, 0.028), 0, 0.9); write('clang', o, 0.42); }
{ const o = buf(0.8); add(o, thud(150, 0.35, 1500), 0, 1.3); add(o, ring(720, 0.4, 0.06), 0, 0.8); for (let i = 0; i < 11; i++) add(o, env(hp(lp(noise(0.05), 2400 + 2600 * Math.abs(rnd())), 500), 0.0004, 0.007), 0.012 + 0.32 * Math.abs(rnd()), 0.9 * Math.abs(rnd()) + 0.3); add(o, knock(410), 0.2, 0.5); add(o, knock(330), 0.33, 0.35); write('crack', room(o), 0.7); }
{ const o = buf(0.3); add(o, thud(105, 0.24, 520), 0, 1); for (let i = 0; i < 7; i++) add(o, env(lp(noise(0.05), 1300 + 900 * Math.abs(rnd())), 0.002, 0.012), 0.015 + 0.13 * Math.abs(rnd()), 0.25 + 0.25 * Math.abs(rnd())); write('land', o, 0.4); }
let total = 0; for (const f of fs.readdirSync(OUT)) total += fs.statSync(path.join(OUT, f)).size; console.log(fs.readdirSync(OUT).length, 'sounds', (total / 1e6).toFixed(2), 'MB');
