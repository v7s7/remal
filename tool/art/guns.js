// Two guns made from two others: the same painting with a second barrel, and the
// same painting shorter, thicker and with embers instead of silver. Places are
// shares of the length of the gun, so they do not depend on the size of the sheet.
const { hsl, rgb } = require('./heroes');

const blank = (w, h) => ({ data: Buffer.alloc(w * h * 4), w, h });
const smooth = (t) => { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); };
function repaint(im, f) {
  for (let i = 0; i < im.w * im.h; i++) { const p = i * 4; if (!im.data[p + 3]) continue; const c = f(...hsl(im.data[p], im.data[p + 1], im.data[p + 2]), (i % im.w) / im.w, ((i / im.w) | 0) / im.w); if (c) [im.data[p], im.data[p + 1], im.data[p + 2]] = rgb(...c); }
  return im;
}

/** The gun with golden fittings gets a second barrel above the first, in blue steel. */
function twoBarrels(im) {
  const W = im.w, up = Math.round(W * 0.026), out = blank(W, im.h + up), S = (v) => Math.round(v * W);
  // what is wood and what is metal, from the picture made soft, so that no single point is wrong
  const wood = new Float32Array(W * im.h), soft = new Float32Array(W * im.h), R = 3;
  for (let i = 0; i < W * im.h; i++) { const p = i * 4, [h, s, l] = hsl(im.data[p], im.data[p + 1], im.data[p + 2]); wood[i] = l < 0.12 ? 0.5 : h < 27 && s > 0.3 && l < 0.5 ? 1 : 0; }
  for (let y = 0; y < im.h; y++) for (let x = 0; x < W; x++) { let a = 0, n = 0; for (let dy = -R; dy <= R; dy++) for (let dx = -R; dx <= R; dx++) { const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= W || Y >= im.h) continue; a += wood[Y * W + X]; n++; } soft[y * W + x] = a / n; }
  // the tube and the bell of the gun are metal, whatever their colour
  const axis = (x) => S(0.0595) - 0.004 * (x - W * 0.35);
  const src = { data: Buffer.from(im.data), w: W, h: im.h };
  for (let i = 0; i < W * im.h; i++) {
    const p = i * 4, x = i % W, y = (i / W) | 0; if (!src.data[p + 3]) continue;
    const [h, s, l] = hsl(src.data[p], src.data[p + 1], src.data[p + 2]);
    const ring = (x > S(0.533) && x < S(0.573)) || (x > S(0.776) && x < S(0.811)), tube = ring || (x > S(0.33) && y < axis(x) + S(0.0125)), end = x > S(0.852), m = tube || end ? 1 : smooth((0.62 - soft[i]) / 0.24);
    if (l < 0.1) continue;
    const a = rgb(207, 0.16 + 0.08 * s, Math.min(1, l * 1.14)), b = rgb(8, Math.min(1, s * 1.05), l * 0.82);
    for (let k = 0; k < 3; k++) src.data[p + k] = a[k] * m + b[k] * (1 - m);
  }
  const put = (x, y, p) => { if (y < 0 || y >= out.h) return; const q = (y * W + x) * 4, a = src.data[p + 3] / 255; if (a <= 0) return; const b = out.data[q + 3] / 255, t = a + b * (1 - a); for (let k = 0; k < 3; k++) out.data[q + k] = (src.data[p + k] * a + out.data[q + k] * b * (1 - a)) / t; out.data[q + 3] = t * 255; };
  // the upper barrel first: the tube with its rings, and at its end the whole bell
  for (let x = S(0.362); x < W; x++) for (let y = 0; y < im.h; y++) if (x > S(0.9) || (y < axis(x) + S(0.012) && y > S(0.04))) put(x, y, (y * W + x) * 4);
  // no light between the two barrels
  for (let x = S(0.362); x < S(0.975); x++) for (let y = Math.round(axis(x)); y < axis(x) + up; y++) { const q = (y * W + x) * 4; if (out.data[q + 3] < 250) { out.data[q] = 34; out.data[q + 1] = 22; out.data[q + 2] = 16; out.data[q + 3] = 255; } }
  for (let x = S(0.362); x < S(0.367); x++) for (let y = 0; y < out.h; y++) { const q = (y * W + x) * 4; if (out.data[q + 3]) { out.data[q] = 34; out.data[q + 1] = 22; out.data[q + 2] = 16; } }
  for (let y = 0; y < im.h; y++) for (let x = 0; x < W; x++) put(x, y + up, (y * W + x) * 4);
  return out;
}

/** The gun with silver inlay becomes short and stout, black, with a wide mouth. */
function thunder(im) {
  const W = im.w, cut0 = 0.582, cut1 = 0.72, w = Math.round(W * (1 - cut1 + cut0)), pad = Math.round(W * 0.03), out = blank(w, im.h + 2 * pad), axis = 0.0655 * W;
  const thick = (x) => 1 + 0.42 * smooth((x - 0.36) / 0.05) + 0.45 * smooth((x - 0.925) / 0.075);
  for (let x = 0; x < w; x++) {
    const from = x / W < cut0 ? x : x + W - w, k = thick(from / W);
    for (let y = 0; y < out.h; y++) {
      const v = (y - pad - axis) / k + axis, y0 = Math.floor(v), t = v - y0, a = (y0 * W + from) * 4, b = a + W * 4, q = (y * w + x) * 4;
      if (y0 < 0 || y0 >= im.h - 1) continue;
      const al = im.data[a + 3] * (1 - t), be = im.data[b + 3] * t, sum = al + be; if (sum <= 0) continue;
      for (let c = 0; c < 3; c++) out.data[q + c] = (im.data[a + c] * al + im.data[b + c] * be) / sum;
      out.data[q + 3] = sum;
    }
  }
  const at = w / W;
  return repaint(out, (h, s, l, x, y) => {
    x *= at;
    const inlay = (x < 0.21 && x > 0.027) || (x > 0.38 && x < 0.64 && (x < 0.538 || x > 0.584) && y * at - pad / W > 0.074);
    if (inlay && l > 0.34) return [20 + 22 * smooth((l - 0.4) / 0.4), 1, 0.3 + 0.36 * smooth((l - 0.34) / 0.4)];
    return [22, 0.10, l * (l > 0.4 ? 0.62 : 0.7)];
  });
}

module.exports = { twoBarrels, thunder };
