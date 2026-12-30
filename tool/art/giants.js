// The giants of the levels (the fourth level of most worlds) have the body of the animal or man they are bigger than, so their steps,
// their falls and the place of a headshot are the same. But nobody may take them for him: before, the enemy book showed the bear and
// the great bear with one picture, and the players asked why he stands there twice. So each has colours of his own.
// Places are shares of the picture in percent, measured on the paintings as they are in the game.
const { hsl, rgb } = require('./heroes');

const inside = (x, y, p) => { let on = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) if ((p[i][1] > y) !== (p[j][1] > y) && x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) on = !on; return on; };
const at = (s) => s.split(' ').map((v) => v.split(',').map(Number));
const ease = (v, a, b) => { const t = Math.max(0, Math.min(1, (v - a) / (b - a))); return t * t * (3 - 2 * t); };
const mix = (a, b, k) => a + (b - a) * k;

// what keeps its colours: the leather mask with its studs, and the horns
const KEEP = {
  ibex: ['5,81 5,69 6,55 6,50 8,46.5 9.5,45 10.5,46.8 15.5,47 16.8,43 17.5,41.5 18.5,43.5 20.5,48.2 22,49 23.6,47 24.8,42 26.6,44 28.6,50 29.1,56 28.7,61.5 26,64.5 24,66.5 19,70.5 14.5,78 11,81',
    '0,0 41,0 40,21 34,25 24,28 19,34 17,38 16.8,43 15.5,47 10.5,46.8 9,45 6,50.5 3,46 0,30'],
  bear: ['0,45 4,45 7,40 9,33 11.4,28.2 13.5,25.3 17,22 20.5,19.5 23.3,19.3 21.8,25 22.8,28.8 25,31.5 27.4,34.2 29,32.5 29.2,24 29,21.5 31,25 33,30 34.3,37 34.5,43 33.8,51 32.4,57 31.4,59.8 22,60.5 12,64.5 8,66.5 2,63 -1,55'],
  viper: ['0,44 2,40 5,34 8,26 10,22.5 13,19.5 16.3,18.6 17,20 15.5,24 16.3,28.5 19,31.7 21,30 21.3,24 22.3,29 22.6,37 21.8,44 20,49.3 14,50.5 7,55 3,54 0.5,49', '9.5,23 9.5,14 13,0 26,0 25,8 21.6,20 21.4,29 19,31.7 16.3,28.5 15.5,24 16.8,18.6'],
  bull: ['5,60 5.2,56 7.5,50 8.2,42 9,40 10.5,38 13,36.6 17,37.8 21,41 24,46 25,51 24.7,55 23,58.5 18,61.5 14,65.5 11,68 7,66', '0,14 7.2,15 5.5,26 7,32 10.2,32.5 9.3,36 9,40 7.6,43.8 3,41 0,33',
    '18,11 22,10.5 27,16 30,21 30.3,27 28.5,34 25,39 21,40.3 18.3,38 17.8,34 20,30 24,28 25,22 23,17 18,13'],
  brute: ['53,47 56,46.2 59,48.5 62,53 65.7,59.2 62.8,59.9 61.6,61.4 65.4,67.2 60.5,64.2 58.6,65.2 56.5,62.9 55.2,63.6 55.3,57 55,50'], // the end of his sash
  basalt: [],
};

// two colours into each other, without passing through a third one
const between = (a, b, k) => (k <= 0 ? rgb(...a) : k >= 1 ? rgb(...b) : rgb(...a).map((v, i) => Math.round(mix(v, rgb(...b)[i], k))));
const WRAP = ['34,14 37,9 45,6 53,8 57,13.5 62,15.3 66,18 70.5,20 63,19 58,17.3 56,20 54,24 48,27 41,25.2 37,21 36,17'].map(at);
const ROBE = ['24.5,29.5 29,25.5 36,20.5 41,25.2 48,27 54,24 58,17.3 63,19 70.5,20 80,22.5 88,31 95.5,38 97,43 93,46.8 93,40.6 86,40.2 80,41.4 79.3,47 76,44.5 73.5,38.5 73,42.5 70,43.4 37,43.2 34.5,44.5 36,40 30,43.6 23,45.8 18,43.5 15,37.5 18,41 23,41.8 26,40 27,36 24.5,32',
  '36,48.8 41,49.2 52.5,49 58,47.6 70.5,48.5 74,53 76,57 80,64 84.5,69 90.5,74.6 82,75.2 76,77.6 70,79 62.5,77.4 63,83.6 50,84.6 41,83 39.6,77 37,73.8 30,70.6 24,71.4 19,74 18,70 27,61 33,54'].map(at);

// the new colour of everything else, from its hue, saturation, light and place
const COAT = {
  // nearly black, with a warm light on his back
  ibex: (h, s, l) => between([18, 0.24, l < 0.1 ? l : 0.09 + (l - 0.1) * 0.42], [34, 0.3, l], ease(l, 0.72, 0.9)),
  // silver, with his white collar
  bear: (h, s, l) => between([212, 0.11, l < 0.1 ? l : l * 1.08], [40, 0.12, Math.min(0.96, l * 1.06)], ease(l, 0.6, 0.8)),
  // black, and his white patches stay
  bull: (h, s, l) => between([222, 0.14, l < 0.08 ? l : 0.08 + (l - 0.08) * 0.5], [38, 0.3, l], ease(l, 0.6, 0.76)),
  // dark green, with the same pale belly
  viper: (h, s, l) => between([mix(132, 92, ease(l, 0.25, 0.65)), 0.32, l < 0.12 ? l : 0.12 + (l - 0.12) * 0.62], [h, s, l], ease(l, 0.74, 0.86)),
  // a red robe and a black scarf; his club, his chains, his belt and his boots are the same
  brute: (h, s, l, X, Y) => (WRAP.some((p) => inside(X, Y, p)) ? rgb(24, 0.08, l * 0.78) : ROBE.some((p) => inside(X, Y, p)) && !(s < 0.22 && l > 0.12) && !(s > 0.62 && l > 0.5 && Y < 47 && (X < 27 || X > 78)) ? rgb(4, 0.58, l < 0.12 ? l : l * 0.86) : null),
  // still hot: red stone and brighter fire. What is left of him when he breaks has cooled down
  basalt: (h, s, l) => (s > 0.55 && l > 0.25 ? between([10, 0.95, l], [h + 12, 1, Math.min(0.9, l * 1.22)], ease(l, 0.25, 0.42)) : l < 0.1 ? null : rgb(mix(4, 16, ease(l, 0.2, 0.6)), 0.52, 0.06 + l * 1.02)),
};

/** The green of the screen that is left between the links of a chain. */
function noGreen(im) {
  const d = Buffer.from(im.data);
  for (let p = 0; p < d.length; p += 4) d[p + 1] = Math.min(d[p + 1], Math.max(d[p], d[p + 2]) + 4);
  return { ...im, data: d };
}

/** The painting of an animal or a man in the colours of the giant. */
function giant(im, name) {
  const keep = KEEP[name].map(at), coat = COAT[name], d = Buffer.from(im.data);
  for (let y = 0; y < im.h; y++) for (let x = 0; x < im.w; x++) {
    const p = (y * im.w + x) * 4; if (d[p + 3] < 4) continue;
    const X = x / im.w * 100, Y = y / im.h * 100; if (keep.some((k) => inside(X, Y, k))) continue;
    const c = coat(...hsl(d[p], d[p + 1], d[p + 2]), X, Y); if (c) [d[p], d[p + 1], d[p + 2]] = c;
  }
  return { ...im, data: d };
}
module.exports = { giant, noGreen };
