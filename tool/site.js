// The browser version for testers, at https://<owner>.github.io/<repo>/
//   node tool/site.js            builds build/site, without the test hook
//   node tool/site.js publish    builds it and puts it on the gh-pages branch
// Try it first: node tool/serve.js 8322 build/site /<repo>/
// FLUTTER names the Flutter 3.50.4 program when plain `flutter` is another version.
// API names another server for the friends' lists; empty hides them. ROOMS is the server where two friends meet.
const { execFileSync } = require('child_process'), fs = require('fs'), os = require('os'), path = require('path');
const root = path.resolve(__dirname, '..'), out = path.join(root, 'build', 'site');
const win = process.platform === 'win32', flutter = process.env.FLUTTER || 'flutter';
const api = process.env.API ?? 'https://rimal-lists.rimal2.workers.dev', rooms = process.env.ROOMS ?? 'wss://rimal-rooms.rimal2.workers.dev';
// signing in on the page (lib/app/away.dart). The address of the page is entered at Google and Apple for these two (docs/online.md);
// at any other address their windows show an error, so build it with both empty there: then the button is gone. None of it is a secret
const logins = {
  GOOGLE_WEB: process.env.GOOGLE_WEB ?? '362898747847-uo7f4rolruaq67rsj1g8p30m3igvspv0.apps.googleusercontent.com',
  APPLE_WEB: process.env.APPLE_WEB ?? 'com.rimal.rimal2.web',
};
const run = (cmd, args, cwd = root, show = false) => execFileSync(cmd, args, { cwd, encoding: 'utf8', stdio: show ? 'inherit' : 'pipe', shell: win && cmd === flutter });
const git = (args, cwd) => (run('git', args, cwd) || '').trim();

const repo = git(['remote', 'get-url', 'origin']).replace(/\.git$/, '').split(/[/:]/).pop();
const publish = process.argv[2] === 'publish';
// the page must match a commit
if (publish && git(['status', '--porcelain', '--', 'lib', 'assets', 'web', 'pubspec.yaml'])) throw new Error('Commit the changes first.');
if (!/\b3\.50\.4\b/.test(run(flutter, ['--version', '--no-version-check']))) throw new Error('This needs Flutter 3.50.4. Set FLUTTER to its program.');

fs.rmSync(out, { recursive: true, force: true });
// WebAssembly needs about half the work for a picture. A browser that does not know it gets the JavaScript, which is built too
run(flutter, ['--no-version-check', 'build', 'web', '--release', '--wasm', '--base-href', `/${repo}/`, `--dart-define=API=${api}`, `--dart-define=ROOMS=${rooms}`, ...Object.entries(logins).map(([k, v]) => `--dart-define=${k}=${v}`), '-o', out], root, true);
// the browser gets the drawing engine from Google's servers, so 36 MB stay out of the branch
fs.rmSync(path.join(out, 'canvaskit'), { recursive: true, force: true });
for (const f of ['flutter.js.map', '.last_build_id']) fs.rmSync(path.join(out, f), { force: true });
// without this file GitHub leaves out folders and files that start with "_" or "."
fs.writeFileSync(path.join(out, '.nojekyll'), '');
if (!publish) return console.log(`Built ${path.relative(root, out)}. Try it: node tool/serve.js 8322 build/site /${repo}/`);

const from = git(['rev-parse', '--short', 'HEAD']), tree = fs.mkdtempSync(path.join(os.tmpdir(), 'site-'));
git(['fetch', 'origin', 'gh-pages']);
git(['worktree', 'add', '--detach', tree, 'origin/gh-pages']);
try {
  for (const f of fs.readdirSync(tree)) if (f !== '.git') fs.rmSync(path.join(tree, f), { recursive: true, force: true });
  fs.cpSync(out, tree, { recursive: true });
  git(['add', '-A'], tree);
  if (!git(['status', '--porcelain'], tree)) return console.log('The page is already up to date.');
  // a note for the commit can follow: node tool/site.js publish "…"
  git(['commit', '-q', '-m', `Web version from ${from}` + (process.argv[3] ? `\n\n${process.argv[3]}` : '')], tree);
  git(['push', 'origin', 'HEAD:gh-pages'], tree);
  console.log(`Published ${from}. It is online in about a minute.`);
} finally {
  git(['worktree', 'remove', '--force', tree]);
}
