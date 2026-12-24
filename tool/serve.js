// Serves a web build for testing in a browser:
//   node tool/serve.js 8321                      build/web at http://localhost:8321/
//   node tool/serve.js 8322 build/site /remal/   the public page, as GitHub serves it
// A missing file is a 404, as on a real server, so a forgotten picture shows up here.
const http = require('http'), fs = require('fs'), path = require('path');
const port = +process.argv[2] || 8321, root = path.resolve(__dirname, '..', process.argv[3] || 'build/web'), base = process.argv[4] || '/';
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.webp': 'image/webp', '.png': 'image/png', '.jpg': 'image/jpeg', '.wav': 'audio/wav', '.ttf': 'font/ttf' };
http.createServer((q, r) => {
  const url = decodeURIComponent(new URL(q.url, 'http://x').pathname);
  if (!url.startsWith(base)) return r.writeHead(302, { Location: base }).end();
  const p = path.normalize(path.join(root, url.slice(base.length)));
  const there = p.startsWith(root) && fs.existsSync(p) && fs.statSync(p).isFile();
  if (!there && path.extname(p)) return r.writeHead(404).end('Not found');
  const f = there ? p : path.join(root, 'index.html');
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
  fs.createReadStream(f).pipe(r);
}).listen(port, '127.0.0.1', () => console.log('http://localhost:' + port + base));
