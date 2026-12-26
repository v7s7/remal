// What Cloudflare starts. It takes nothing but functions from this file, so the
// lists and their numbers are in lists.js.
import { counters, LISTS } from './limits.js';
import { handle, sweep } from './lists.js';

const doors = counters(LISTS);

export default {
  fetch: (request, env) => handle(request, env.DB, Date.now(), { ...env, ...doors }),
  scheduled: (event, env, ctx) => ctx.waitUntil(sweep(env.DB, event.scheduledTime)),
};
