// A copy of the live database on this Mac, once a week. It holds the names and the progress of players: it never goes
// into the repo, which everybody can read, but into a folder that only the user of this Mac can open.
//
//   node server/backup.mjs now             makes a copy at once
//   node server/backup.mjs                 only when the newest one is a week old: this runs every day
//   node server/backup.mjs check [FILE]    loads the newest one, or FILE, into a database and counts what is in it
//   node server/backup.mjs restore FILE TO makes a database out of it that dev.js can open. The live one is never touched
//   node server/backup.mjs install         lets macOS run it every day at 13:00, or when the Mac wakes up after that
//   node server/backup.mjs remove          ends that. The copies stay
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';

const DAY = 86400000, KEEP = 8, NAME = /^rimal-lists-(\d{4}-\d\d-\d\d)\.sql\.gz$/, here = path.dirname(fileURLToPath(import.meta.url));
export const FOLDER = path.join(os.homedir(), 'Rimal2-Backups');
/** The daily run has a copy of this file: macOS does not let it look into Documents. */
const HOME = path.join(os.homedir(), 'Library', 'Application Support', 'Rimal2-Backup'), LABEL = 'rimal2.backup', AGENT = path.join(os.homedir(), 'Library', 'LaunchAgents', `${LABEL}.plist`);

/** Cloudflare's tool with the sign-in that belongs to the game only. */
export function wrangler(...args) {
  const npx = process.platform === 'win32' ? 'npx.cmd' : 'npx';
  return execFileSync(npx, ['--yes', 'wrangler@4.177.0', ...args], {
    cwd: here, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 10 * 60000, shell: process.platform === 'win32',
    env: { ...process.env, XDG_CONFIG_HOME: path.join(os.homedir(), '.config', 'rimal-cloudflare'), PATH: `${path.dirname(process.execPath)}${path.delimiter}${process.env.PATH}` },
  });
}

/** A window that stays until somebody has read it: a small note in the corner is gone too soon. */
function tell(text) {
  console.log(text);
  if (process.platform !== 'darwin') return;
  execFileSync('/usr/bin/osascript', ['-e', 'on run argv', '-e', 'display dialog (item 1 of argv) with title "Rimal 2" buttons {"OK"} default button 1 giving up after 43200', '-e', 'end run', text], { stdio: 'ignore' });
}

export const copies = (folder = FOLDER) => (fs.existsSync(folder) ? fs.readdirSync(folder).filter((f) => NAME.test(f)).sort() : []);
const madeOn = (file) => Date.parse(NAME.exec(file)[1]);

/** Loads a copy into a new database, here in the memory or at [to]. Throws when anything of it is broken or missing. */
export function restore(file, to = ':memory:') {
  if (to !== ':memory:' && fs.existsSync(to)) throw new Error(`${to} is there already`);
  const db = new DatabaseSync(to);
  db.exec(gunzipSync(fs.readFileSync(file)).toString());
  if (db.prepare('PRAGMA integrity_check').get().integrity_check !== 'ok') throw new Error('the copy is broken');
  const rows = Object.fromEntries(db.prepare("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '%_cf_%' ORDER BY name").all().map(({ name }) => [name, db.prepare(`SELECT COUNT(*) AS n FROM "${name}"`).get().n]));
  for (const t of ['players', 'groups', 'members', 'days', 'months', 'medals', 'logins', 'phones', 'saves']) if (!(t in rows)) throw new Error(`the table ${t} is missing`);
  if (!rows.players) throw new Error('there is no player in the copy');
  const waiting = db.prepare("SELECT COUNT(*) AS n FROM pragma_table_info('players') WHERE name = 'hide'").get().n ? db.prepare('SELECT COUNT(*) AS n FROM players WHERE hide = 2').get().n : 0;
  db.close();
  return { rows, waiting };
}

/** Makes a copy, proves that it can be loaded, and keeps the last eight. */
export function copy({ folder = FOLDER, now = Date.now(), ask = wrangler, from = '--remote' } = {}) {
  fs.mkdirSync(folder, { recursive: true, mode: 0o700 });
  fs.chmodSync(folder, 0o700);
  const plain = path.join(folder, 'new.sql'), packed = path.join(folder, 'new.sql.gz'), to = path.join(folder, `rimal-lists-${new Date(now).toISOString().slice(0, 10)}.sql.gz`);
  try {
    fs.writeFileSync(plain, '', { mode: 0o600 });
    ask('d1', 'export', 'rimal-lists', from, '--skip-confirmation', '--output', plain);
    fs.writeFileSync(packed, gzipSync(fs.readFileSync(plain)), { mode: 0o600 });
    const found = restore(packed);
    fs.renameSync(packed, to);
    for (const old of copies(folder).slice(0, -KEEP)) fs.unlinkSync(path.join(folder, old));
    return { file: to, ...found };
  } finally {
    for (const f of [plain, packed]) fs.rmSync(f, { force: true });
  }
}

/** What runs every day. Without internet it waits for the next day, but never longer than nine days without a word. */
export function daily({ folder = FOLDER, now = Date.now(), ask = wrangler, say = tell } = {}) {
  const last = copies(folder).at(-1), old = last ? (now - madeOn(last)) / DAY : Infinity;
  if (old < 7) return 'enough';
  try {
    const { file, waiting } = copy({ folder, now, ask });
    if (waiting) say(`رمال 2: أسماء مبلّغ عنها تنتظرك (${waiting}). اكتب لـ Claude: «ورّني الأسماء المخفية في رمال».\n\nReported names wait for you: ${waiting}. Tell Claude: "show me the hidden names in Rimal".`);
    return file;
  } catch (e) {
    const why = `${e.stderr || e.message}`;
    if (old < 9 && /ENOTFOUND|EAI_AGAIN|ENETDOWN|ENETUNREACH|fetch failed|network/i.test(why)) return 'offline';
    console.error(why);
    say('رمال 2: النسخة الاحتياطية الأسبوعية لم تنجح. اكتب لـ Claude: «صلّح النسخة الاحتياطية لرمال».\n\nThe weekly copy of the players\' data did not work. Tell Claude: "fix the Rimal backup".');
    return 'failed';
  }
}

const plist = (script) => `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>${LABEL}</string>
  <key>ProgramArguments</key><array><string>/bin/zsh</string><string>${script}</string></array>
  <key>StartCalendarInterval</key><dict><key>Hour</key><integer>13</integer><key>Minute</key><integer>0</integer></dict>
  <key>ProcessType</key><string>Background</string>
</dict></plist>
`;

/** Writes down what macOS needs to run it. */
export function prepare() {
  fs.mkdirSync(HOME, { recursive: true, mode: 0o700 });
  for (const f of ['backup.mjs', 'wrangler.toml']) fs.copyFileSync(path.join(here, f), path.join(HOME, f));
  // also when Node itself has moved or is gone he hears about it
  const script = path.join(HOME, 'run.sh');
  fs.writeFileSync(script, `cd "\${0:h}"
export PATH="${path.dirname(process.execPath)}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
{ date; node --no-warnings backup.mjs; } >> log.txt 2>&1 || osascript -e 'display dialog "رمال 2: النسخة الاحتياطية لا تعمل. اكتب لـ Claude: «صلّح النسخة الاحتياطية لرمال».

The weekly copy does not run. Tell Claude: \\"fix the Rimal backup\\"." with title "Rimal 2" buttons {"OK"} default button 1 giving up after 43200'
tail -n 200 log.txt > log.new && mv log.new log.txt
`, { mode: 0o700 });
  fs.mkdirSync(path.dirname(AGENT), { recursive: true });
  fs.writeFileSync(AGENT, plist(script));
  return script;
}

function install() {
  if (process.platform !== 'darwin') throw new Error('Only for the Mac');
  prepare();
  const me = `gui/${process.getuid()}`;
  try { execFileSync('/bin/launchctl', ['bootout', `${me}/${LABEL}`], { stdio: 'ignore' }); } catch { /* it was not there */ }
  execFileSync('/bin/launchctl', ['bootstrap', me, AGENT]);
  console.log(`It runs every day at 13:00 and makes a copy once a week, in ${FOLDER}`);
}

function remove() {
  try { execFileSync('/bin/launchctl', ['bootout', `gui/${process.getuid()}/${LABEL}`], { stdio: 'ignore' }); } catch { /* it was not there */ }
  fs.rmSync(AGENT, { force: true });
  console.log(`It does not run any more. The copies stay in ${FOLDER}`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [what, a, b] = process.argv.slice(2);
  const show = ({ rows }) => console.log(Object.entries(rows).map(([t, n]) => `${t} ${n}`).join(', '));
  if (what === 'now') {
    const c = copy();
    console.log(c.file);
    show(c);
  } else if (what === 'check') {
    const file = a ?? path.join(FOLDER, copies().at(-1) ?? 'none');
    console.log(file);
    show(restore(file));
  } else if (what === 'restore' && a && b) show(restore(a, b));
  else if (what === 'install') install();
  else if (what === 'remove') remove();
  else if (what === undefined) console.log(daily());
  else throw new Error('now, check [FILE], restore FILE TO, install or remove');
}
