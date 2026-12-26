// A slow and bad connection to a server on this computer, for testing:
//   node tool/slow.js 8791 8790 120      whoever talks to port 8791 talks to 8790, 120 ms each way
//   curl localhost:8791/~cut             the line is dead, and nobody is told, as in a tunnel
//   curl localhost:8791/~mend            a new line works again. The old one stays dead
//   curl localhost:8791/~wait/300        now 300 ms each way
const net = require('net');
const [port, to, ms] = process.argv.slice(2).map(Number);
let wait = ms || 0, cut = false, lines = new Set();

/// Passes on whatever comes, later and in the same order, never quite the same time.
function pass(from, into, line) {
  // one timer for the first one that waits: two timers of the same time may change places
  const row = [];
  const next = () => {
    while (row.length && row[0].at <= Date.now()) {
      const { f } = row.shift();
      if (!line.dead) f();
    }
    if (row.length) setTimeout(next, Math.max(1, row[0].at - Date.now()));
  };
  const later = (f) => {
    const at = Math.max(row.at(-1)?.at ?? 0, Date.now() + wait * (1 + 0.25 * Math.random()));
    if (row.push({ at, f }) === 1) setTimeout(next, Math.max(1, at - Date.now()));
  };
  from.on('data', (d) => later(() => into.write(d)));
  from.on('end', () => later(() => into.end()));
  from.on('error', () => later(() => into.destroy()));
}

net.createServer((a) => {
  a.once('data', (first) => {
    const ask = /^GET \/~(\w+)\/?(\d*)/.exec(first.toString('latin1'));
    if (ask) {
      if (ask[1] === 'wait') wait = +ask[2];
      if (ask[1] === 'cut') for (const l of lines) l.dead = true;
      if (ask[1] !== 'wait') cut = ask[1] === 'cut';
      const text = `${wait} ms, ${cut ? 'cut' : 'open'}, ${lines.size} lines\n`;
      return a.end(`HTTP/1.1 200 OK\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\nContent-Length: ${text.length}\r\n\r\n${text}`);
    }
    if (cut) return a.destroy();
    const line = { dead: false }, b = net.connect(to, '127.0.0.1');
    lines.add(line);
    a.setNoDelay();
    b.setNoDelay();
    pass(a, b, line);
    pass(b, a, line);
    a.emit('data', first);
    a.on('close', () => lines.delete(line) && !line.dead && b.end());
  });
  a.on('error', () => {});
}).listen(port, '127.0.0.1', () => console.log(`${port} > ${to}, ${wait} ms each way`));
