// Real recordings for the sounds listed in `recipes`, cut and mixed from the
// CC0 packs "RPG Audio" and "Impact Sounds" by Kenney (tool/sfx/kenney), and
// from the free recordings of a bow, a gun, a dog and a falcon in tool/sfx/free.
// Where they come from: assets/sfx/CREDITS.md. Needs ffmpeg. Run: node tool/sfx/real.js (or with the names of some)
// The other sounds are still made by make.js, which leaves these alone.
const fs = require('fs'), path = require('path'), { spawnSync } = require('child_process');
const R = 32000, SRC = ['kenney', 'free'].map((d) => path.join(__dirname, d)), OUT = path.join(__dirname, '..', '..', 'assets', 'sfx');

// name: [loudness, lift, [recording, starts at, gain, from, to, speed, floor] ...]
// Loudness is in dB and counts only what a phone speaker can play (above
// about 300 Hz). Lift makes the bright part of a dull recording stronger, so a
// heavy thud is still heard on a phone. "from" and "to" are seconds inside the
// recording. Without them it starts where the sound starts and runs to its end.
// Speed 0.9 plays it slower and deeper; nothing under the floor (Hz) is kept,
// which takes the wind out of a recording made outside.
const recipes = {
  coin: [-26, 0, ['handleCoins2', 0, 1, 0.035, 0.16]],
  coins: [-23, 0, ['handleCoins', 0, 1]],
  upgrade_income: [-23, 0, ['handleCoins', 0, 1], ['handleCoins2', 0.3, 3], ['handleCoins2', 0.55, 2.2]],
  clang: [-26, 0, ['impactMetal_medium_000', 0, 1]],
  crack: [-26, 1.5, ['impactPlank_medium_001', 0, 1], ['impactMetal_heavy_001', 0, 0.45], ['impactWood_light_000', 0.11, 0.5], ['impactWood_light_003', 0.2, 0.35], ['impactWood_medium_002', 0.31, 0.25]],
  land: [-31, 1.5, ['impactSoft_heavy_003', 0, 1], ['footstep_snow_001', 0.01, 0.4]],
  // only the start of the pick hits: later the iron rings, and a boulder has none
  rock: [-28, 2, ['impactMining_000', 0, 1, 0, 0.3], ['impactMining_003', 0.07, 0.6, 0, 0.3], ['footstep_concrete_001', 0.17, 0.4], ['footstep_concrete_003', 0.26, 0.3], ['footstep_concrete_004', 0.38, 0.2]],
  // the same pitch three times: knocking, not a tune
  knock: [-27, 1, ['impactWood_medium_000', 0, 1], ['impactWood_medium_001', 0.17, 0.9], ['impactWood_medium_004', 0.34, 1]],
  tap: [-26, 1, ['impactWood_light_004', 0, 1, 0, 0.1]],
  pick: [-25, 0, ['bookFlip3', 0, 1], ['impactWood_light_000', 0.06, 0.3]],
  mission: [-27, 0, ['bookFlip2', 0, 1], ['bookClose', 0.36, 0.25]],
  pump_back: [-27, 0, ['metalClick', 0, 1, 0.07, 0.24]],
  pump_fwd: [-27, 0, ['metalLatch', 0, 1]],
  // the string of a real bow, the thump of its wood, then the air behind the arrow
  bow_release1: [-22, 0.4, ['archery', 0, 1, 0.124, 0.36], ['impactPlank_medium_001', 0.002, 0.45, 0, 0.16, 0.76], ['knifeSlice2', 0.014, 0.32, 0.2, 0.42, 0.95]],
  bow_release2: [-22, 0.4, ['archery', 0, 1, 0.674, 0.9], ['impactPlank_medium_001', 0.002, 0.45, 0, 0.16, 0.72], ['knifeSlice2', 0.014, 0.34, 0.2, 0.42, 0.9]],
  bow_release3: [-22, 0.4, ['archery', 0, 1, 0.674, 0.9, 0.92], ['impactPlank_medium_001', 0.002, 0.45, 0, 0.16, 0.68], ['knifeSlice2', 0.014, 0.32, 0.2, 0.42, 0.86]],
  // leather and wood under tension
  bow_draw: [-32, 1, ['handleSmallLeather', 0, 1, 0.12, 0.29, 0.55]],
  // a real shot in the open, with its echo from the plain
  musket_shot1: [-20, 0.8, ['shotgun', 0, 1, 0, 1.05], ['metalClick', 0, 0.25, 0.07, 0.2]],
  musket_shot2: [-20, 0.8, ['shotgun', 0, 1, 0, 1.05, 0.9], ['impactPlank_medium_001', 0.004, 0.2]],
  // an arrow or a ball that finds somebody, and one that finds the head
  hit: [-29, 1.5, ['impactSoft_heavy_003', 0, 1, 0, 0.24, 1.5], ['impactWood_light_001', 0.004, 0.35, 0, 0.08]],
// each one heavier than the one before: a crack, a crack that splinters, and one with iron and a stone in it. The same
  // height every time, only more of it, so that a row of them never sounds like a tune
  head1: [-21, 1.2, ['impactWood_light_003', 0, 1.1, 0, 0.12, 1.2], ['impactSoft_heavy_003', 0.003, 0.9, 0, 0.24, 1.25], ['impactPlank_medium_001', 0.002, 0.5, 0, 0.12, 1.15], ['impactMetal_medium_000', 0.005, 0.14, 0, 0.12, 1.4]],
  head2: [-20, 1.2, ['impactWood_light_003', 0, 1.1, 0, 0.12, 1.2], ['impactSoft_heavy_003', 0.003, 1, 0, 0.26, 1.1], ['impactPlank_medium_001', 0.002, 0.9, 0, 0.2, 1.1], ['impactMining_000', 0.004, 0.45, 0, 0.12, 1.2], ['impactWood_light_000', 0.06, 0.3, 0, 0.1, 1.2]],
  head3: [-19, 1.2, ['impactWood_light_003', 0, 1.1, 0, 0.12, 1.2], ['impactSoft_heavy_003', 0.003, 1.2, 0, 0.3, 0.95], ['impactPlank_medium_001', 0.002, 1, 0, 0.24, 1], ['impactMining_000', 0.004, 0.7, 0, 0.16, 1.1], ['impactMetal_heavy_001', 0.006, 0.3, 0, 0.16, 1], ['impactMining_003', 0.07, 0.35, 0, 0.18, 1.1]],
  // a peregrine: a short call and the long one, then four quick ones
  falcon1: [-22, 0, ['falcon', 0, 1, 8.98, 10.06, 1, 900]],
  falcon2: [-22, 0, ['falcon', 0, 1, 7.4, 8.42, 1, 900]],
  // two barks, one bark
  dog1: [-21, 0.6, ['dog', 0, 1, 1.47, 1.76, 1.06, 180], ['dog', 0.27, 0.95, 2.69, 2.95, 1.06, 180]],
  dog2: [-21, 0.6, ['dog', 0, 1, 1.47, 1.8, 1.12, 180]],
  // two powers come together: a blade is drawn and strikes once
  combo: [-20, 0.5, ['drawKnife3', 0, 1.6], ['impactMetal_heavy_000', 0.3, 1], ['impactPlank_medium_001', 0.3, 0.5]],
  // a star falls into its place on the leather: metal on wood with a few coins, the next one heavier, but not higher
  star1: [-22, 0.8, ['impactPlank_medium_001', 0, 0.8, 0, 0.2, 1.05], ['impactMetal_medium_000', 0.003, 0.4, 0, 0.3], ['handleCoins2', 0.05, 0.7, 0.035, 0.2]],
  star2: [-21, 0.9, ['impactPlank_medium_001', 0, 1, 0, 0.24, 1.0], ['impactMetal_medium_000', 0.003, 0.5, 0, 0.35], ['impactSoft_heavy_003', 0.002, 0.6, 0, 0.24, 1.1], ['handleCoins2', 0.05, 0.9, 0.035, 0.3]],
  star3: [-20.5, 1, ['impactPlank_medium_001', 0, 1.1, 0, 0.26, 0.95], ['impactMetal_medium_000', 0.003, 0.5, 0, 0.4], ['impactMetal_heavy_001', 0.005, 0.45, 0, 0.5], ['impactSoft_heavy_003', 0.002, 1, 0, 0.3, 1], ['handleCoins', 0.07, 0.9]],
  bow_nock: [-27, 1, ['impactWood_light_001', 0, 1, 0, 0.09]],
  bow_quiver: [-27, 1, ['handleSmallLeather', 0, 1]],
  // a hammer on one piece of metal, then the blade is drawn
  upgrade_weapon: [-25, 0, ['impactMetal_heavy_000', 0, 0.85], ['impactMetal_heavy_000', 0.2, 0.75], ['impactMetal_heavy_000', 0.4, 1], ['drawKnife3', 0.62, 3]],
  upgrade_rate: [-18, 0, ['knifeSlice', 0, 1], ['knifeSlice2', 0.24, 0.7, 0.1]],
};

const cache = {};
const file = (name) => SRC.flatMap((d) => ['.ogg', '.flac'].map((e) => path.join(d, name + e))).find((f) => fs.existsSync(f));
function pcm(name) {
  if (cache[name]) return cache[name];
  const r = spawnSync('ffmpeg', ['-v', 'error', '-i', file(name), '-ac', '1', '-ar', String(R), '-f', 's16le', '-'], { maxBuffer: 1 << 28 });
  if (r.status !== 0 || !r.stdout.length) throw new Error('ffmpeg could not read ' + name + ': ' + (r.error || r.stderr));
  const a = new Float32Array(r.stdout.length >> 1);
  for (let i = 0; i < a.length; i++) a[i] = r.stdout.readInt16LE(i * 2) / 32768;
  return (cache[name] = a);
}
const top = (a) => { let m = 0; for (const v of a) m = Math.max(m, Math.abs(v)); return m; };
// the part of a recording that is used, with soft ends so nothing clicks
function part(name, from, to, speed = 1, floor = 0) {
  const a = pcm(name), m = top(a);
  let s = from === undefined ? Math.max(0, a.findIndex((v) => Math.abs(v) > 0.04 * m) - Math.round(0.003 * R)) : Math.round(from * R);
  const e = to === undefined ? a.length : Math.min(a.length, Math.round(to * R)), raw = a.subarray(s, e);
  const o = speed === 1 ? Float32Array.from(raw) : new Float32Array(Math.floor((raw.length - 1) / speed));
  if (speed !== 1) for (let i = 0; i < o.length; i++) { const x = i * speed, k = Math.floor(x); o[i] = raw[k] + (raw[k + 1] - raw[k]) * (x - k); }
  if (floor) for (let n = 0; n < 4; n++) o.set(hp(o, floor));
  const fin = Math.min(o.length, Math.round(0.002 * R)), fout = Math.min(o.length, Math.round((to === undefined ? 0.01 : 0.03) * R));
  for (let i = 0; i < fin; i++) o[i] *= i / fin;
  for (let i = 0; i < fout; i++) o[o.length - 1 - i] *= i / fout;
  return o;
}
// without what lies under a frequency
const hp = (a, f) => { const k = 1 - Math.exp(-2 * Math.PI * f / R); let y = 0; return a.map((x) => x - (y += k * (x - y))); };
// loudness of the part that sounds, as a phone plays it, in dB
function loud(a) {
  const W = 160, env = [], p = hp(hp(a, 300), 300);
  for (let i = 0; i + W <= p.length; i += W) { let s = 0; for (let k = 0; k < W; k++) s += p[i + k] * p[i + k]; env.push(s / W); }
  const m = Math.max(...env); let s = env.findIndex((v) => v > m * 0.0025), e = env.length - 1;
  while (e > s && env[e] < m * 0.0009) e--;
  let sum = 0; for (let i = s; i <= e; i++) sum += env[i];
  return 10 * Math.log10(sum / (e - s + 1));
}
// one sharp peak may not keep the whole sound quiet: the highest part is pressed
const HOLD = 0.4, FULL = 0.89, press = (v) => { const x = Math.abs(v); return x < HOLD ? v : Math.sign(v) * (HOLD + (FULL - HOLD) * Math.tanh((x - HOLD) / (FULL - HOLD))); };
function build(name) {
  const [level, lift, ...parts] = recipes[name], cut = parts.map(([f, , , from, to, speed, floor]) => part(f, from, to, speed, floor));
  let o = new Float32Array(Math.max(...parts.map(([, at], i) => Math.round(at * R) + cut[i].length)));
  parts.forEach(([, at, gain], i) => { const k = Math.round(at * R); for (let j = 0; j < cut[i].length; j++) o[k + j] += cut[i][j] * gain; });
  // no rumble that only uses up room, and the lift
  o = hp(o, 110); const bright = hp(hp(o, 500), 500); o = o.map((v, i) => v + lift * bright[i]);
  // as loud as asked, at most 8 dB into the press
  const g = Math.min(Math.pow(10, (level - loud(o)) / 20), 2.5 * FULL / top(o)), n = o.length, b = Buffer.alloc(44 + n * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(R, 24); b.writeUInt32LE(R * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(press(o[i] * g) * 32767), 44 + i * 2);
  fs.writeFileSync(path.join(OUT, name + '.wav'), b);
  return [n / R, 20 * Math.log10(top(o) * g / FULL)];
}
if (require.main === module) for (const name of process.argv.length > 2 ? process.argv.slice(2) : Object.keys(recipes)) { const [s, over] = build(name); console.log(name.padEnd(16), s.toFixed(2) + ' s', over > 0 ? 'pressed ' + over.toFixed(1) + ' dB' : ''); }
module.exports = { names: Object.keys(recipes) };
