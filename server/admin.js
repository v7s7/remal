// Who may open the page of the owner in the game (settings, tap the version five times).
//   node server/admin.js code            makes a code and prints it. It works once, for 30 days, and replaces an older one
//   node server/admin.js                 who is an admin
//   node server/admin.js out ID          he is none any more
// With --local it asks the database of `wrangler dev` on this computer.
import { randomInt } from 'node:crypto';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { wrangler } from './backup.mjs';
import { sha256 } from './login.js';

const LETTERS = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
export const newCode = () => Array.from({ length: 10 }, () => LETTERS[randomInt(LETTERS.length)]).join('');

/** Only the hash of the code is stored. */
export const storing = async (code, today) => `INSERT INTO settings (name, value, at, who) VALUES ('code', '${await sha256(code)}', ${today}, '') ON CONFLICT (name) DO UPDATE SET value = excluded.value, at = excluded.at`;

export function out(id) {
  if (!/^[a-z0-9]{12}$/.test(id ?? '')) throw new Error('Who? The id has 12 letters and numbers');
  return `DELETE FROM admins WHERE player = '${id}'`;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [what, id] = process.argv.slice(2).filter((a) => a !== '--local'), where = process.argv.includes('--local') ? '--local' : '--remote';
  const ask = (sql) => JSON.parse(wrangler('d1', 'execute', 'rimal-lists', where, '--json', '--command', sql));
  if (what === 'code') {
    const code = newCode();
    ask(await storing(code, Math.floor((Date.now() + 3 * 3600000) / 86400000)));
    console.log(`${code.slice(0, 5)}-${code.slice(5)}`);
  } else {
    if (what === 'out') ask(out(id));
    else if (what) throw new Error('code, or out ID');
    const [{ results }] = ask("SELECT a.player, p.name, date(a.made * 86400, 'unixepoch') AS since FROM admins a LEFT JOIN players p ON p.id = a.player");
    if (results.length) console.table(results);
    else console.log('Nobody is an admin.');
  }
}
