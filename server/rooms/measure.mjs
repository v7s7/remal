// Is the server of the rooms well, and how far away is it?
//   node server/rooms/measure.mjs ws://localhost:8790
// Two made-up phones meet in a room of their own, talk for a while, one of them comes back after a cut, a third one is
// sent away. Prints how long a word takes from one phone to the other.
const at = process.argv[2] ?? 'ws://localhost:8790', words = +(process.argv[3] ?? 100);
const letters = '23456789ABCDEFGHJKMNPQRSTUVWXYZ', any = (n) => Array.from({ length: n }, () => letters[Math.floor(Math.random() * letters.length)]).join('');
const code = any(6), wait = (ms) => new Promise((r) => setTimeout(r, ms));

function phone(name, more = {}) {
  const ws = new WebSocket(`${at}/v1/room/${code}`), heard = [], waiting = [], key = more.key ?? (any(20).toLowerCase());
  const p = {
    key, ws, heard, closed: false,
    say: (j) => ws.send(JSON.stringify(j)),
    /// The next word of this kind.
    hear: (k) => new Promise((yes, no) => {
      const i = heard.findIndex((j) => j.k === k);
      if (i >= 0) return yes(heard.splice(i, 1)[0]);
      const t = setTimeout(() => no(new Error(`${name} never heard "${k}"`)), 8000);
      waiting.push({ k, yes: (j) => (clearTimeout(t), yes(j)) });
    }),
  };
  ws.onopen = () => p.say({ k: 'in', key, who: { n: name }, v: 1, ...more.word });
  ws.onclose = () => (p.closed = true);
  ws.onmessage = ({ data }) => {
    const j = data === 'pong' ? { k: 'pong' } : JSON.parse(data), i = waiting.findIndex((w) => w.k === j.k);
    i >= 0 ? waiting.splice(i, 1)[0].yes(j) : heard.push(j);
  };
  return p;
}
const right = (what, ok) => { if (!ok) throw new Error('wrong: ' + what); console.log('ok   ' + what); };

const nobody = phone('nobody');
right('no room without the one who makes it', (await nobody.hear('no')).why === 'none');
const a = phone('a', { word: { new: true } });
right('the first one has seat 0', (await a.hear('in')).seat === 0);
let b = phone('b');
const inB = await b.hear('in');
right('the second one has seat 1 and sees who is there', inB.seat === 1 && inB.there && inB.who.n === 'a');
right('the first one is told', (await a.hear('there')).who.n === 'b');
const c = phone('c');
right('a third one is sent away', (await c.hear('no')).why === 'full');
b.ws.send('ping');
await b.hear('pong');
right('ping', true);
const times = [];
for (let i = 0; i < words; i++) {
  const from = performance.now();
  a.say({ k: 's', t: i, a: [100, 101, 102] });
  const j = await b.hear('s');
  if (j.t !== i) throw new Error('not in order');
  times.push(performance.now() - from);
  await wait(30);
}
times.sort((x, y) => x - y);
right(`${words} words from one phone to the other: half of them in ${times[words >> 1].toFixed(0)} ms, nearly all in ${times[Math.floor(words * 0.95)].toFixed(0)} ms`, true);
b.ws.close();
await a.hear('gone');
b = phone('b', { key: b.key });
right('he comes back to his seat', (await b.hear('in')).seat === 1);
await a.hear('there');
for (const p of [a, b]) p.ws.close();
