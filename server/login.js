// Is this login really from Apple or Google? The phone brings a signed letter
// (an ID token); the public keys of both companies tell if it is genuine.
const HOUR = 3600000;
const sources = {
  a: { keys: 'https://appleid.apple.com/auth/keys', from: ['https://appleid.apple.com'], ids: 'APPLE_IDS' },
  g: { keys: 'https://www.googleapis.com/oauth2/v3/certs', from: ['https://accounts.google.com', 'accounts.google.com'], ids: 'GOOGLE_IDS' },
};
const rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, text = new TextEncoder();
const bytes = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const part = (s) => JSON.parse(new TextDecoder().decode(bytes(s)));
export const sha256 = async (s) => [...new Uint8Array(await crypto.subtle.digest('SHA-256', text.encode(s)))].map((b) => b.toString(16).padStart(2, '0')).join('');

/** The public keys stay here for an hour. An unknown one is asked for again, but not all the time. */
const kept = {};
async function keyFor(kind, kid, env, now) {
  const load = env.keys ?? (async (url) => (await fetch(url)).json());
  let k = kept[kind];
  if (!k || now - k.at > HOUR || (!k.list.some((x) => x.kid === kid) && now - k.at > 60000)) {
    k = kept[kind] = { at: now, list: (await load(sources[kind].keys)).keys ?? [] };
  }
  return k.list.find((x) => x.kid === kid);
}

/** Null when the letter is false, too old, or meant for another app. Otherwise
 *  a number that is always the same for this person in this game. */
export async function whoIs(kind, token, nonce, env, now) {
  const from = Object.hasOwn(sources, kind) ? sources[kind] : null, ids = (from && env[from.ids] || '').split(',').filter(Boolean);
  if (!ids.length || typeof token !== 'string' || token.length > 4000) return null;
  try {
    const [h, p, sig, more] = token.split('.'), head = part(h), say = part(p);
    if (more !== undefined || head.alg !== 'RS256') return null;
    const jwk = await keyFor(kind, head.kid, env, now);
    if (!jwk) return null;
    const key = await crypto.subtle.importKey('jwk', { kty: 'RSA', n: jwk.n, e: jwk.e }, rsa, false, ['verify']);
    if (!await crypto.subtle.verify(rsa, key, bytes(sig), text.encode(`${h}.${p}`))) return null;
    if (!from.from.includes(say.iss) || !ids.includes(say.aud) || !(say.exp * 1000 > now) || typeof say.sub !== 'string' || !say.sub) return null;
    // the nonce of this one try is signed into the letter: a stolen one is worth nothing. The phone sent its SHA-256 there
    // and shows the nonce itself only here. Up to build 13 the game sent none with Google; a letter with a SHA-256 in it
    // is from a newer one, and must not get in without
    const fits = typeof nonce === 'string' && nonce.length >= 16 && say.nonce === await sha256(nonce);
    if (!fits && (kind === 'a' || nonce || /^[0-9a-f]{64}$/.test(say.nonce))) return null;
    return await sha256(`${kind}:${say.sub}`);
  } catch {
    return null;
  }
}

/** Apple wants to hear that an account is gone. Needs the key of the game
 *  (APPLE_KEY, APPLE_KEY_ID, APPLE_TEAM); without it nothing is sent. */
export async function tellApple(code, env, now) {
  if (!env.APPLE_KEY || typeof code !== 'string' || !code || code.length > 2000) return false;
  const web = (s) => btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''), send = env.send ?? fetch;
  const id = env.APPLE_IDS.split(',')[0], at = Math.floor(now / 1000), pem = bytes(env.APPLE_KEY.replace(/-----[^-]+-----|\s/g, ''));
  try {
    const key = await crypto.subtle.importKey('pkcs8', pem, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign']);
    const body = `${web(JSON.stringify({ alg: 'ES256', kid: env.APPLE_KEY_ID }))}.${web(JSON.stringify({ iss: env.APPLE_TEAM, iat: at, exp: at + 300, aud: 'https://appleid.apple.com', sub: id }))}`;
    const secret = `${body}.${web(String.fromCharCode(...new Uint8Array(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, text.encode(body)))))}`;
    const ask = (path, more) => send(`https://appleid.apple.com/auth/${path}`, { method: 'POST', headers: { 'content-type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams({ client_id: id, client_secret: secret, ...more }).toString() });
    const got = await (await ask('token', { code, grant_type: 'authorization_code' })).json();
    if (!got.refresh_token) return false;
    return (await ask('revoke', { token: got.refresh_token, token_type_hint: 'refresh_token' })).ok;
  } catch (e) {
    console.error('Apple was not told', e.message);
    return false;
  }
}
