// The server on this computer, for testing:
//   node server/dev.js                 http://localhost:8787, forgets everything at the end
//   node server/dev.js 8787 build/ladder.db   keeps the lists in a file
import http from 'node:http';
import { handle } from './lists.js';
import { openD1 } from './d1.js';

const port = +process.argv[2] || 8787, db = openD1(process.argv[3]);
http.createServer(async (q, r) => {
  const parts = [];
  for await (const p of q) parts.push(p);
  const answer = await handle(new Request(`http://localhost:${port}${q.url}`, { method: q.method, headers: q.headers, body: q.method === 'POST' ? Buffer.concat(parts) : undefined }), db, Date.now(), process.env);
  console.log(q.method, q.url.split('?')[0], answer.status);
  r.writeHead(answer.status, Object.fromEntries(answer.headers)).end(Buffer.from(await answer.arrayBuffer()));
}).listen(port, '127.0.0.1', () => console.log(`http://localhost:${port}`));
