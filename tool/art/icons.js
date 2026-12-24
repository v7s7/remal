// Makes every app icon from art/raw/app_icon.png:  node tool/art/icons.js
const fs = require('fs'), path = require('path'), sharp = require('sharp');
const root = path.join(__dirname, '..', '..'), at = (...p) => path.join(root, ...p);
const src = at('art/raw/app_icon.png');

/** The whole painting, no transparency (Apple refuses it). */
const plain = (size, file) => sharp(src).resize(size, size, { kernel: 'lanczos3' }).removeAlpha().png({ compressionLevel: 9 }).toFile(file);

/** The painting in the middle [part], its edges continued outward, for phones that cut icons to a circle. */
async function roomy(size, part, file) {
  const inner = Math.round(size * part), a = Math.floor((size - inner) / 2), b = size - inner - a;
  const mid = await sharp(src).resize(inner, inner, { kernel: 'lanczos3' }).removeAlpha().png().toBuffer();
  await sharp(mid).extend({ top: a, left: a, bottom: b, right: b, extendWith: 'mirror' }).png({ compressionLevel: 9 }).toFile(file);
}

/** Tiny icons show only the face. */
const face = (size, file) => sharp(src).extract({ left: 110, top: 90, width: 560, height: 560 }).resize(size, size, { kernel: 'lanczos3' }).png().toFile(file);

(async () => {
  const jobs = [];
  for (const [name, k] of Object.entries({ mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 })) {
    const dir = at(`android/app/src/main/res/mipmap-${name}`);
    jobs.push(plain(48 * k, path.join(dir, 'ic_launcher.png')), roomy(108 * k, 0.8, path.join(dir, 'ic_launcher_art.png')));
  }
  const ios = at('ios/Runner/Assets.xcassets/AppIcon.appiconset');
  for (const i of JSON.parse(fs.readFileSync(path.join(ios, 'Contents.json'), 'utf8')).images) {
    jobs.push([i.filename, Math.round(parseFloat(i.size) * parseInt(i.scale))]);
  }
  const seen = new Map(jobs.filter(Array.isArray));
  await Promise.all([
    ...jobs.filter((j) => !Array.isArray(j)),
    ...[...seen].map(([f, px]) => plain(px, path.join(ios, f))),
    plain(192, at('web/icons/Icon-192.png')),
    plain(512, at('web/icons/Icon-512.png')),
    roomy(192, 0.86, at('web/icons/Icon-maskable-192.png')),
    roomy(512, 0.86, at('web/icons/Icon-maskable-512.png')),
    face(64, at('web/favicon.png')),
  ]);
  console.log('icons done');
})();
