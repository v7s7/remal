// Stands in for Apple and Google on this computer (node server/dev.js 8787 login), to try the login of the web page:
// a page with two made-up people and "Cancel", and letters signed with a key that is new with every start.
import { sha256 } from './login.js';
const rsa = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, b64 = (x) => Buffer.from(typeof x === 'string' ? x : JSON.stringify(x)).toString('base64url');
const safe = (s) => String(s).replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);

/** [env]: what the server has to believe. [page]: the window of Apple or Google, or null for another address. */
export async function pretend(port) {
  const pair = await crypto.subtle.generateKey({ ...rsa, modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) }, true, ['sign', 'verify']);
  const jwk = { ...await crypto.subtle.exportKey('jwk', pair.publicKey), kid: 'here' };
  const letter = async (way, aud, sub, nonce) => {
    const body = `${b64({ alg: 'RS256', kid: 'here' })}.${b64({ iss: way === 'apple' ? 'https://appleid.apple.com' : 'https://accounts.google.com', aud, sub: await sha256(sub), exp: Math.floor(Date.now() / 1000) + 600, nonce })}`;
    return `${body}.${Buffer.from(await crypto.subtle.sign(rsa, pair.privateKey, Buffer.from(body))).toString('base64url')}`;
  };
  return {
    env: { APPLE_IDS: 'com.rimal.rimal2,pretend', GOOGLE_IDS: 'pretend', keys: async () => ({ keys: [jwk] }) },
    page: async (url) => {
      const u = new URL(url, `http://localhost:${port}`), way = /^\/pretend\/(apple|google)$/.exec(u.pathname)?.[1], q = u.searchParams;
      if (!way) return null;
      const back = q.get('redirect_uri');
      // only to a page on this computer
      if (!/^http:\/\/(localhost|127\.0\.0\.1)[:/]/.test(back ?? '')) return '<h1>redirect_uri?</h1>';
      const go = (o) => safe(`${back}#${new URLSearchParams({ state: q.get('state'), ...o })}`);
      const who = async (name) => `<a href="${go({ id_token: await letter(way, q.get('client_id'), name, q.get('nonce')), ...(way === 'apple' ? { code: 'pretend' } : {}) })}">${name}</a>`;
      return `<!DOCTYPE html><meta name="viewport" content="width=device-width"><title>Not ${way}</title><style>body{font:20px system-ui;text-align:center}a{display:block;margin:14px auto;padding:14px;width:260px;border:2px solid #333;border-radius:12px}</style>
<h3>This is not ${way}, only a test</h3>${await who('Test One')}${await who('Test Two')}<a href="${go({ error: 'access_denied' })}">Cancel</a>`;
    },
  };
}
