import test from 'node:test';
import assert from 'node:assert/strict';
import { handle } from './lists.js';
import { sha256, tellApple } from './login.js';
import { openD1 } from './d1.js';

const now = 20812 * 86400000 + 9 * 3600000, rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
const b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
const pair = await crypto.subtle.generateKey({ ...rsa, modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) }, true, ['sign', 'verify']);
const jwk = { ...await crypto.subtle.exportKey('jwk', pair.publicKey), kid: 'k1' }, nonce = 'n'.repeat(32);
const env = { APPLE_IDS: 'com.rimal.rimal2', GOOGLE_IDS: 'web.apps,ios.apps', keys: async () => ({ keys: [jwk] }) };
/** A letter as Apple or Google would sign it. */
async function letter(kind, sub, more = {}, head = {}) {
  const say = { iss: kind === 'a' ? 'https://appleid.apple.com' : 'https://accounts.google.com', aud: kind === 'a' ? 'com.rimal.rimal2' : 'web.apps', sub, exp: now / 1000 + 600, nonce: await sha256(nonce), ...more };
  const body = `${b64({ alg: 'RS256', kid: 'k1', ...head })}.${b64(say)}`;
  return `${body}.${Buffer.from(await crypto.subtle.sign(rsa, pair.privateKey, Buffer.from(body))).toString('base64url')}`;
}

class World {
  constructor() { this.db = openD1(); this.n = 0; }
  phone(name = '') { const n = ++this.n; return { name, id: `player${String(n).padStart(6, '0')}`, key: String(n).repeat(22).slice(0, 22) }; }
  async ask(p, path, body) {
    const r = await handle(new Request(`http://x${path}`, { method: body ? 'POST' : 'GET', headers: { authorization: `Bearer ${p.id}.${p.key}` }, body: body ? JSON.stringify({ rules: 1, day: 20812, me: { name: p.name }, ...body }) : undefined }), this.db, now, env);
    return { status: r.status, ...(await r.json()) };
  }
  async login(p, kind, sub, more, head) {
    const r = await this.ask(p, '/v1/login', { kind, nonce, token: await letter(kind, sub, more, head) });
    if (r.status === 200) p.id = r.player;
    return r;
  }
}

test('sign in, save, and go on with another phone', async () => {
  const w = new World(), a = w.phone('عزيز'), id = a.id;
  assert.deepEqual(await w.login(a, 'a', '001.x'), { status: 200, player: id, rev: 0 });
  assert.deepEqual(await w.ask(a, '/v1/save', { rev: 0, save: '{"gold":5}' }), { status: 200, rev: 1 });
  assert.deepEqual(await w.ask(a, '/v1/save', { rev: 1, save: '{"gold":5}' }), { status: 200, rev: 1 }, 'the same again is no new save');
  const b = w.phone();
  assert.deepEqual(await w.login(b, 'a', '001.x'), { status: 200, player: id, rev: 1, save: '{"gold":5}' });
  assert.equal(b.id, id);
  assert.deepEqual(await w.ask(b, '/v1/save', { rev: 1, save: '{"gold":9}' }), { status: 200, rev: 2 });
  // the first phone still knows only the first save: nothing is lost, he chooses
  assert.deepEqual(await w.ask(a, '/v1/save', { rev: 1, save: '{"gold":6}' }), { status: 200, rev: 2, save: '{"gold":9}', other: true });
  assert.deepEqual(await w.ask(a, '/v1/save?rev=2'), { status: 200, rev: 2 });
  assert.deepEqual(await w.ask(a, '/v1/save?rev=1'), { status: 200, rev: 2, save: '{"gold":9}' });
  assert.deepEqual(await w.ask(a, '/v1/save', { rev: 2, save: '{"gold":6}' }), { status: 200, rev: 3 });
  // both phones keep their lists
  assert.equal((await w.ask(b, '/v1/sync', {})).status, 200);
});

test('the web page signs in with an id of its own at Apple, and finds the same player', async () => {
  const was = env.APPLE_IDS;
  env.APPLE_IDS = 'com.rimal.rimal2,com.rimal.rimal2.web';
  try {
    const w = new World(), phone = w.phone('عزيز'), page = w.phone();
    await w.login(phone, 'a', '001.x');
    await w.ask(phone, '/v1/save', { rev: 0, save: '{"gold":5}' });
    assert.deepEqual(await w.login(page, 'a', '001.x', { aud: 'com.rimal.rimal2.web' }), { status: 200, player: phone.id, rev: 1, save: '{"gold":5}' });
  } finally {
    env.APPLE_IDS = was;
  }
});

test('a false letter opens nothing', async () => {
  const w = new World(), p = w.phone();
  const bad = [['a', '1', { aud: 'com.other' }], ['a', '1', { iss: 'https://evil.example' }], ['a', '1', { exp: now / 1000 - 1 }], ['a', '1', { nonce: 'x' }], ['a', '1', { sub: '' }], ['a', '1', {}, { alg: 'none' }], ['a', '1', {}, { kid: 'k2' }], ['g', '1', { aud: 'com.rimal.rimal2' }]];
  for (const b of bad) assert.deepEqual([(await w.login(p, ...b)).error, b[2]], ['login', b[2]]);
  const good = await letter('a', '1'), forged = good.split('.');
  forged[1] = b64({ ...JSON.parse(Buffer.from(forged[1], 'base64url')), sub: '2' });
  for (const [kind, token] of [['a', forged.join('.')], ['a', `${good}.x`], ['a', 'x'], ['a', null], ['x', good], ['constructor', good], ['g', good]]) assert.equal((await w.ask(p, '/v1/login', { kind, nonce, token })).status, 403);
  // without a login nothing is kept
  assert.equal((await w.ask(p, '/v1/save', { rev: 0, save: '{}' })).status, 403);
  // and a server without the settings lets nobody in
  const r = await handle(new Request('http://x/v1/login', { method: 'POST', headers: { authorization: `Bearer ${p.id}.${p.key}` }, body: JSON.stringify({ rules: 1, kind: 'a', nonce, token: good }) }), w.db, now);
  assert.equal(r.status, 403);
});

test('a save is an object, and not too long', async () => {
  const w = new World(), p = w.phone();
  await w.login(p, 'g', '1');
  for (const save of [null, 5, '[]', 'x', `{"a":"${'x'.repeat(12000)}"}`]) assert.equal((await w.ask(p, '/v1/save', { rev: 0, save })).status, 400);
  assert.equal((await w.ask(p, '/v1/save', { save: '{}' })).status, 400);
  // a number that no save had: nothing is written
  assert.deepEqual(await w.ask(p, '/v1/save', { rev: 7, save: '{}' }), { status: 200, rev: 0, other: true });
});

test('what he played before he signed in goes along', async () => {
  const w = new World(), a = w.phone('عزيز'), run = 'A'.repeat(300);
  await w.login(a, 'g', '7');
  const mine = (await w.ask(a, '/v1/groups', { name: 'قديمة' })).groups[0].code;
  const b = w.phone('عزيز'), old = b.id;
  const other = (await w.ask(b, '/v1/groups', { name: 'جديدة', days: [{ day: 20812, points: 800, run }] })).groups[0].code;
  await w.ask(b, `/v1/groups/${mine}/join`, {});
  await w.login(b, 'g', '7');
  const l = await w.ask(b, '/v1/sync', {});
  assert.deepEqual(l.groups.map((g) => [g.code, g.owner, g.members.length, g.members[0].today]).sort(), [[mine, a.id, 1, 800], [other, a.id, 1, 800]].sort());
  // the number he had before is gone
  assert.equal((await w.db.prepare('SELECT COUNT(*) AS n FROM players').first()).n, 1);
  assert.notEqual(old, b.id);
});

test('two people on one phone stay two', async () => {
  const w = new World(), p = w.phone('عزيز');
  await w.login(p, 'a', '1');
  await w.ask(p, '/v1/groups', { name: 'ربع' });
  const first = p.id;
  assert.equal((await w.login(p, 'a', '2')).error, 'taken', 'he signs out first');
  // his Google login may lead to the same progress
  assert.equal((await w.login(p, 'g', '1')).player, first);
  const q = w.phone('عبود');
  await w.login(q, 'a', '2');
  p.id = first;
  const r = await w.login(p, 'a', '2');
  assert.equal(r.player, q.id);
  assert.equal((await w.db.prepare('SELECT COUNT(*) AS n FROM members WHERE player = ?').bind(first).first()).n, 1, 'the group of the first one stays his');
});

test('deleting takes the login, the phones and the progress away', async () => {
  const w = new World(), a = w.phone('عزيز'), b = w.phone();
  await w.login(a, 'a', '1');
  await w.ask(a, '/v1/save', { rev: 0, save: '{"gold":5}' });
  await w.login(b, 'a', '1');
  assert.equal((await w.ask(b, '/v1/delete', {})).gone, true);
  for (const t of ['players', 'logins', 'phones', 'saves']) assert.equal((await w.db.prepare(`SELECT COUNT(*) AS n FROM ${t}`).first()).n, 0, t);
  // he can start again
  const c = w.phone();
  assert.deepEqual(await w.login(c, 'a', '1'), { status: 200, player: c.id, rev: 0 });
});

test('Apple hears that an account is gone', async () => {
  const k = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const APPLE_KEY = `-----BEGIN PRIVATE KEY-----\n${Buffer.from(await crypto.subtle.exportKey('pkcs8', k.privateKey)).toString('base64')}\n-----END PRIVATE KEY-----`;
  const sent = [], send = async (url, o) => { sent.push([url, new URLSearchParams(o.body)]); return new Response(JSON.stringify({ refresh_token: 'r1' })); };
  assert.equal(await tellApple('code1', { APPLE_IDS: 'com.rimal.rimal2', APPLE_KEY, APPLE_KEY_ID: 'K', APPLE_TEAM: 'T', send }, now), true);
  assert.deepEqual(sent.map(([u, b]) => [u.split('/').pop(), b.get('client_id'), b.get('code') ?? b.get('token')]), [['token', 'com.rimal.rimal2', 'code1'], ['revoke', 'com.rimal.rimal2', 'r1']]);
  const [h, p, sig] = sent[0][1].get('client_secret').split('.');
  assert.ok(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, k.publicKey, Buffer.from(sig, 'base64url'), Buffer.from(`${h}.${p}`)));
  assert.equal(await tellApple('code1', { APPLE_IDS: 'x', send }, now), false, 'without the key nothing is sent');
});
