import assert from 'node:assert/strict';
import test from 'node:test';
import { BURST, CODE, HELD, LONGEST, Room } from './room.js';

const key = (c) => c.repeat(20);

function place() {
  const all = [], kept = { room: undefined, puts: 0 }, clock = { now: 0 };
  const room = new Room({ get: async () => kept.room, put: async (r) => ((kept.room = structuredClone(r)), kept.puts++) }, () => all.filter((s) => s.open), () => clock.now);
  const line = () => {
    const s = { seat: null, many: false, open: true, heard: [], shut: null, send: (t) => s.heard.push(t === 'pong' ? t : JSON.parse(t)), close: (code, why) => ((s.open = false), (s.shut = [code, why]), room.gone(s)) };
    all.push(s);
    return s;
  };
  const enter = async (k, more = {}) => {
    const s = line();
    await room.word(s, JSON.stringify({ k: 'in', key: k, who: { n: k[0] }, v: 1, ...more }));
    return s;
  };
  // a phone with the newer game, which knows rooms of four
  const sit = (k, more = {}) => enter(key(k), { seats: 4, v: 2, ...more });
  const cut = (s) => ((s.open = false), room.gone(s));
  return { room, line, enter, sit, cut, kept, clock };
}

test('two friends meet, and hear each other', async () => {
  const p = place(), a = await p.enter(key('a'), { new: true });
  assert.deepEqual(a.heard, [{ k: 'in', seat: 0, there: false, who: null, v: 0 }]);
  const b = await p.enter(key('b'));
  assert.deepEqual(b.heard, [{ k: 'in', seat: 1, there: true, who: { n: 'a' }, v: 1 }]);
  assert.deepEqual(a.heard[1], { k: 'there', who: { n: 'b' }, v: 1 });
  await p.room.word(a, '{"k":"s","t":5}');
  await p.room.word(b, '{"k":"s","t":6}');
  assert.deepEqual([b.heard.at(-1).t, a.heard.at(-1).t], [5, 6]);
});

test('a third one, a wrong code and a code that is taken', async () => {
  const p = place();
  assert.deepEqual((await p.enter(key('a'))).heard, [{ k: 'no', why: 'none' }]);
  await p.enter(key('a'), { new: true });
  assert.deepEqual((await p.enter(key('x'), { new: true })).heard, [{ k: 'no', why: 'taken' }]);
  await p.enter(key('b'));
  const c = await p.enter(key('c'));
  assert.deepEqual([c.heard, c.open], [[{ k: 'no', why: 'full' }], false]);
});

test('his line breaks: the friend hears it, and he gets his seat back', async () => {
  const p = place(), a = await p.enter(key('a'), { new: true }), b = await p.enter(key('b'));
  b.open = false;
  p.room.gone(b);
  assert.deepEqual(a.heard.at(-1), { k: 'gone' });
  const again = await p.enter(key('b'));
  assert.equal(again.heard[0].seat, 1);
  assert.equal(a.heard.at(-1).k, 'there');
  // nothing new was written down for that
  assert.equal(p.kept.puts, 2);
});

test('he is back before the server knows that the old line is dead', async () => {
  const p = place(), a = await p.enter(key('a'), { new: true }), b = await p.enter(key('b')), again = await p.enter(key('b'));
  assert.deepEqual([b.open, b.shut[1], again.seat], [false, 'again', 1]);
  assert.ok(!a.heard.some((w) => w.k === 'gone'));
  await p.room.word(a, '{"k":"s"}');
  assert.equal(again.heard.at(-1).k, 's');
});

test('the room is still there while the one who made it is in another app', async () => {
  const p = place(), a = await p.enter(key('a'), { new: true });
  a.open = false;
  p.room.gone(a);
  const b = await p.enter(key('b'));
  assert.deepEqual(b.heard, [{ k: 'in', seat: 1, there: false, who: { n: 'a' }, v: 1 }]);
  assert.deepEqual((await p.enter(key('a'), { new: true })).heard[0], { k: 'in', seat: 0, there: true, who: { n: 'b' }, v: 1 });
});

test('nonsense, words that are too long and too many of them', async () => {
  const p = place(), x = p.line();
  await p.room.word(x, 'hello');
  assert.deepEqual([x.heard, x.open], [[{ k: 'no', why: 'bad' }], false]);
  assert.equal((await p.enter('short')).heard[0].why, 'bad');
  assert.equal((await p.enter(key('a'), { new: true, who: { n: 'a'.repeat(400) } })).heard[0].why, 'bad');
  const a = await p.enter(key('a'), { new: true }), b = await p.enter(key('b'));
  await p.room.word(a, 'x'.repeat(LONGEST + 1));
  assert.equal(a.shut[1], 'long');
  for (let i = 0; i < BURST - 1; i++) await p.room.word(b, '{}');
  assert.ok(b.open);
  await p.room.word(b, '{}');
  assert.equal(b.shut[1], 'often');
  // five words a second are never too many
  const c = await p.enter(key('b'));
  for (let i = 0; i < 2000; i++) {
    p.clock.now += 200;
    await p.room.word(c, '{}');
  }
  assert.ok(c.open);
});

test('four friends: everybody hears everybody, and who said it', async () => {
  const p = place(), a = await p.sit('a', { new: true }), b = await p.sit('b'), c = await p.sit('c'), d = await p.sit('d');
  assert.deepEqual(a.heard[0], { k: 'in', seat: 0, all: [] });
  assert.deepEqual(d.heard, [{ k: 'in', seat: 3, all: ['a', 'b', 'c'].map((n, f) => ({ f, who: { n }, there: true })) }]);
  assert.deepEqual(a.heard.slice(1), ['b', 'c', 'd'].map((n, i) => ({ k: 'there', f: i + 1, who: { n } })));
  await p.room.word(c, '{"k":"s","t":5,"f":0}');
  for (const s of [a, b, d]) assert.deepEqual(s.heard.at(-1), { k: 's', t: 5, f: 2 }, 'nobody speaks for somebody else');
  assert.notEqual(c.heard.at(-1).k, 's');
  assert.deepEqual((await p.sit('e')).heard, [{ k: 'no', why: 'full' }]);
  // not a word at all
  const had = a.heard.length;
  await p.room.word(b, 'x');
  await p.room.word(b, '{}');
  assert.equal(a.heard.length, had);
});

test('who leaves for good frees his chair, who is only away keeps it for a while', async () => {
  const p = place(), a = await p.sit('a', { new: true }), b = await p.sit('b');
  await p.sit('c');
  await p.sit('d');
  await p.room.word(b, '{"k":"bye"}');
  assert.deepEqual(a.heard.at(-1), { k: 'bye', f: 1 });
  await p.cut(b);
  assert.equal(a.heard.at(-1).k, 'bye', 'and then he is not gone once more');
  const e = await p.sit('e');
  assert.deepEqual([e.seat, a.heard.at(-1)], [1, { k: 'there', f: 1, who: { n: 'e' } }]);
  await p.cut(e);
  assert.deepEqual(a.heard.at(-1), { k: 'gone', f: 1 });
  assert.equal((await p.sit('x')).heard[0].why, 'full');
  assert.equal((await p.sit('e')).seat, 1);
  await p.cut(p.room.at(1));
  p.clock.now += HELD + 1;
  assert.equal((await p.sit('x')).seat, 1);
  assert.equal((await p.sit('e')).heard[0].why, 'full');
});

test('games with different rules do not meet, and both are told', async () => {
  // an old one comes to a new one: it hears the rules of the others, and says by itself that one of them has to update
  let p = place(), a = await p.sit('a', { new: true }), old = await p.enter(key('o'));
  assert.deepEqual([old.heard, old.open], [[{ k: 'in', seat: 1, there: true, who: { n: 'a' }, v: 2 }], false]);
  assert.deepEqual(a.heard.at(-1), { k: 'old', who: { n: 'o' } });
  assert.equal((await p.sit('b')).seat, 1, 'and he has taken no chair');
  // a new one comes to an old one
  p = place();
  old = await p.enter(key('o'), { new: true });
  a = await p.sit('a');
  assert.deepEqual([a.heard, old.heard.at(-1)], [[{ k: 'no', why: 'old' }], { k: 'there', who: { n: 'a' }, v: 2 }]);
  // and the next version comes to this one
  p = place();
  a = await p.sit('a', { new: true });
  assert.equal((await p.sit('b', { v: 3 })).heard[0].why, 'old');
  assert.equal(a.heard.at(-1).k, 'old');
  // whoever is alone may update and come back
  await p.cut(a);
  assert.equal((await p.sit('a', { v: 3 })).seat, 0);
});

test('codes', () => {
  assert.ok(CODE.test('ABC234') && !CODE.test('ABC230') && !CODE.test('abc234') && !CODE.test('ABCDEFG') && !CODE.test('ABCIL2'));
});
