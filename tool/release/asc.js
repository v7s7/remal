// Talks to App Store Connect. The key lies outside the repo: ASC_KEY_ID and ASC_ISSUER_ID name it, and its file is
// ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8. Nothing of it is ever printed or committed.
const crypto = require('crypto'), fs = require('fs'), os = require('os'), path = require('path');
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss } = process.env;
if (!kid || !iss) { console.log('Set ASC_KEY_ID and ASC_ISSUER_ID first (docs/testflight.md).'); process.exit(1); }
const part = (o) => Buffer.from(JSON.stringify(o)).toString('base64url'), now = Math.floor(Date.now() / 1000);
const head = part({ alg: 'ES256', kid, typ: 'JWT' }) + '.' + part({ iss, iat: now, exp: now + 1100, aud: 'appstoreconnect-v1' });
const key = fs.readFileSync(path.join(os.homedir(), '.appstoreconnect', 'private_keys', `AuthKey_${kid}.p8`));
const jwt = head + '.' + crypto.sign('sha256', Buffer.from(head), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url');

module.exports = async (where, body, method) => {
  const r = await fetch('https://api.appstoreconnect.apple.com/v1/' + where, { method: method ?? (body ? 'POST' : 'GET'), headers: { Authorization: 'Bearer ' + jwt, 'Content-Type': 'application/json' }, body: body && JSON.stringify(body) });
  const j = r.status === 204 ? {} : await r.json();
  if (!r.ok) console.log(where.split('?')[0], r.status, j.errors?.map((e) => e.detail).join(' | '));
  return j;
};
