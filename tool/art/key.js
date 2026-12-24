// Green-screen keyer: finds the green, makes it transparent, removes the green
// tint from edges, and separates the picture into its connected objects.
const sharp = require('sharp');

/** warm: how green a colour may stay compared with its red (0.80 sand .. 1 olive plants).
 *  'edge' keeps green clothes and only cleans the edges. */
async function key(file, { warm = 0.9, crop = null } = {}) {
  let im = sharp(file).removeAlpha();
  if (crop) im = im.extract(crop);
  const { data, info } = await im.raw().toBuffer({ resolveWithObject: true });
  const W = info.width, H = info.height, N = W * H, out = Buffer.alloc(N * 4);
  let br = 0, bg = 0, bb = 0, n = 0;
  for (let i = 0; i < N; i++) {
    const r = data[i * 3], g = data[i * 3 + 1], b = data[i * 3 + 2];
    if (g > 190 && r < 70 && b < 70) { br += r; bg += g; bb += b; n++; }
  }
  br /= n; bg /= n; bb /= n;
  const span = bg - Math.max(br, bb), edge = warm === 'edge', w = edge ? 0.95 : warm;
  let close = null;
  if (edge) {
    // pixels less than 4 away from the green screen
    close = new Uint8Array(N);
    for (let i = 0; i < N; i++) {
      if (data[i * 3 + 1] - Math.max(data[i * 3], data[i * 3 + 2]) < 0.5 * span) continue;
      const x = i % W, y = (i / W) | 0;
      for (let dy = -4; dy <= 4; dy++) for (let dx = -4; dx <= 4; dx++) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < W && Y < H) close[Y * W + X] = 1; }
    }
  }
  for (let i = 0; i < N; i++) {
    const r = data[i * 3], g = data[i * 3 + 1], b = data[i * 3 + 2];
    let a = 1 - Math.min(1, Math.max(0, (g - Math.max(r, b) - 0.10 * span) / (0.72 * span)));
    if (a < 0.07) a = 0; if (a > 0.96) a = 1;
    let R = r, G = g, B = b;
    if (edge && !close[i] && g - Math.max(r, b) < 0.45 * span) { out[i * 4] = r; out[i * 4 + 1] = g; out[i * 4 + 2] = b; out[i * 4 + 3] = 255; continue; } // green cloth or leaves
    if (a > 0 && a < 1) { R = (r - (1 - a) * br) / a; G = (g - (1 - a) * bg) / a; B = (b - (1 - a) * bb) / a; }
    R = Math.max(0, Math.min(255, R)); B = Math.max(0, Math.min(255, B));
    // a warm colour never has more green than this; bluish colours are capped by their blue instead
    const cap = R >= B ? Math.max(R * w, (R + B) / 2) : Math.max(B * 1.0, (R + B) / 2);
    G = Math.min(G, cap);
    G = Math.max(0, Math.min(255, G));
    out[i * 4] = R; out[i * 4 + 1] = G; out[i * 4 + 2] = B; out[i * 4 + 3] = Math.round(a * 255);
  }
  return label({ out, W, H });
}

function label(k) {
  const { out, W, H } = k, N = W * H, lab = new Int32Array(N), q = new Int32Array(N), comps = [];
  for (let s = 0; s < N; s++) {
    if (lab[s] || out[s * 4 + 3] <= 40) continue;
    const id = comps.length + 1; let h = 0, t = 0, x0 = W, x1 = 0, y0 = H, y1 = 0; q[t++] = s; lab[s] = id;
    while (h < t) {
      const p = q[h++], x = p % W, y = (p / W) | 0;
      if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= W || Y >= H) continue;
        const m = Y * W + X; if (!lab[m] && out[m * 4 + 3] > 40) { lab[m] = id; q[t++] = m; }
      }
    }
    comps.push({ id, n: t, x0, x1, y0, y1 });
  }
  comps.sort((a, b) => b.n - a.n);
  return { ...k, lab, comps };
}

/** Copy of the picture keeping only some objects, trimmed: {data,w,h,left,top}. */
function take(k, ids, pad = 3) {
  const { out, W, H, lab } = k, set = new Set(ids), o = Buffer.from(out);
  let x0 = W, x1 = 0, y0 = H, y1 = 0;
  for (let i = 0; i < W * H; i++) {
    let keep = set.has(lab[i]); const x = i % W, y = (i / W) | 0;
    if (!keep && lab[i] === 0 && o[i * 4 + 3] > 0)
      for (let dy = -2; dy <= 2 && !keep; dy++) for (let dx = -2; dx <= 2; dx++) {
        const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < W && Y < H && set.has(lab[Y * W + X])) { keep = true; break; }
      }
    if (!keep) o.fill(0, i * 4, i * 4 + 4);
    else { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; }
  }
  return crop({ data: o, w: W, h: H }, Math.max(0, x0 - pad), Math.max(0, y0 - pad), Math.min(W - 1, x1 + pad), Math.min(H - 1, y1 + pad));
}

function crop(im, x0, y0, x1, y1) {
  const w = x1 - x0 + 1, h = y1 - y0 + 1, d = Buffer.alloc(w * h * 4);
  for (let y = 0; y < h; y++) im.data.copy(d, y * w * 4, ((y + y0) * im.w + x0) * 4, ((y + y0) * im.w + x0 + w) * 4);
  return { data: d, w, h, left: x0, top: y0 };
}

const img = (im) => sharp(im.data, { raw: { width: im.w, height: im.h, channels: 4 } });
module.exports = { key, take, crop, img, label };
