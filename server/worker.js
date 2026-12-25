// What Cloudflare starts. It takes nothing but functions from this file, so the
// lists and their numbers are in lists.js.
import { handle } from './lists.js';

export default { fetch: (request, env) => handle(request, env.DB, Date.now(), env) };
