// The server on this computer, for testing:
//   node server/dev.js                        http://localhost:8787, forgets everything at the end
//   node server/dev.js 8787 build/ladder.db   keeps the lists in a file
//   node server/dev.js 8787 build/world.db on   the lists of countries and world too ("on" may stand anywhere,
//                                               and WORLD=on before the command does the same). Players: crowd.js
// With "limits" it counts like the real one, and then every phone needs an address: the header cf-connecting-ip.
import { mkdirSync, readFileSync } from 'node:fs';
import http from 'node:http';
import { dirname } from 'node:path';
import { handle } from './lists.js';
import { counters } from './limits.js';
import { openD1 } from './d1.js';

const words = process.argv.slice(2), args = words.filter((a) => !['on', 'limits'].includes(a)), env = { ...process.env };
if (words.includes('on')) env.WORLD = 'on';
if (words.includes('limits')) Object.assign(env, counters(readFileSync(new URL('./wrangler.toml', import.meta.url), 'utf8')));
if (args[1]) mkdirSync(dirname(args[1]), { recursive: true });
const port = +args[0] || 8787, db = openD1(args[1]);
http.createServer(async (q, r) => {
  const parts = [];
  for await (const p of q) parts.push(p);
  // x-now sets the clock for one request, so that crowd.js can play the days before today. Only this file knows it
  const answer = await handle(new Request(`http://localhost:${port}${q.url}`, { method: q.method, headers: q.headers, body: q.method === 'POST' ? Buffer.concat(parts) : undefined }), db, Number(q.headers['x-now']) || Date.now(), env);
  if (!q.headers['x-now']) console.log(q.method, q.url.split('?')[0], answer.status);
  r.writeHead(answer.status, Object.fromEntries(answer.headers)).end(Buffer.from(await answer.arrayBuffer()));
}).listen(port, '127.0.0.1', () => console.log(`http://localhost:${port}${env.WORLD === 'on' ? ', with countries and world' : ''}`));
