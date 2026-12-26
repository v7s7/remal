// Names that are hidden from everybody, and what the owner decides about them.
//   node server/names.js                 who is hidden, and who reported him
//   node server/names.js fine ID         the name is fine: everybody sees it again, and no report can hide it any more
//   node server/names.js away ID         the name is bad: it stays hidden until he takes another one
// With --local it asks the database of `wrangler dev` on this computer.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { wrangler } from './backup.mjs';

/** Reporters who came together, or have hardly played, are perhaps one and the same person. */
export const list = `SELECT p.id, p.name AS name_now, r.name AS reported, CASE p.hide WHEN 2 THEN 'waits' ELSE 'away' END AS state, COUNT(r.reporter) AS reports,
  GROUP_CONCAT(COALESCE(date(q.made * 86400, 'unixepoch') || ' with ' || q.stars || ' stars', 'gone'), '; ') AS reporters_since
  FROM players p LEFT JOIN reports r ON r.who = p.id LEFT JOIN players q ON q.id = r.reporter WHERE p.hide IN (2, 3) GROUP BY p.id, r.name ORDER BY p.hide, MAX(r.day) DESC LIMIT 100`;

export function decide(what, id) {
  if (!/^[a-z0-9]{12}$/.test(id ?? '')) throw new Error('Whose name? The id has 12 letters and numbers');
  if (what === 'fine') return `UPDATE players SET hide = 4 WHERE id = '${id}'; DELETE FROM reports WHERE who = '${id}'`;
  // the reports stay: when he goes back to the old name, one more hides it
  if (what === 'away') return `UPDATE players SET hide = 3 WHERE id = '${id}'`;
  throw new Error('fine or away');
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2).filter((a) => a !== '--local'), where = process.argv.includes('--local') ? '--local' : '--remote';
  const ask = (sql) => JSON.parse(wrangler('d1', 'execute', 'rimal-lists', where, '--json', '--command', sql));
  if (args.length) {
    ask(decide(...args));
    console.log('Done. The lists show it with their next count, usually within ten minutes.');
  }
  const [{ results }] = ask(list);
  if (results.length) console.table(results);
  else console.log('No name is hidden.');
}
