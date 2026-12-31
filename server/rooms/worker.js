// What Cloudflare starts: every room is one Durable Object, which sleeps while nobody talks.
import { DurableObject } from 'cloudflare:workers';
import { counters, may, netOf, ROOMS } from '../limits.js';
import { CODE, HOURS, Room } from './room.js';

const { DOOR } = counters(ROOMS);

/// A socket of Cloudflare as room.js knows it. The seat hangs on the socket itself, so it is still there after a sleep.
class Line {
  constructor(ws) {
    this.ws = ws;
  }
  get seat() {
    return this.ws.deserializeAttachment()?.seat ?? null;
  }
  set seat(seat) {
    this.ws.serializeAttachment({ seat, many: this.many });
  }
  get many() {
    return this.ws.deserializeAttachment()?.many ?? false;
  }
  set many(many) {
    this.ws.serializeAttachment({ seat: this.seat, many });
  }
  send(text) {
    this.ws.send(text);
  }
  close(code, why) {
    this.ws.close(code, why);
  }
}

export class TeamRoom extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.lines = new WeakMap();
    // "are you there?" is answered without waking anybody
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
    this.room = new Room(
      {
        get: async () => (this.kept ??= await ctx.storage.get('room')),
        put: async (room) => {
          if (!this.kept) await ctx.storage.setAlarm(Date.now() + HOURS * 3600000);
          this.kept = room;
          await ctx.storage.put('room', room);
        },
      },
      () => ctx.getWebSockets().filter((ws) => ws.readyState === WebSocket.OPEN).map((ws) => this.line(ws)),
    );
  }

  line(ws) {
    if (!this.lines.has(ws)) this.lines.set(ws, new Line(ws));
    return this.lines.get(ws);
  }

  async fetch() {
    // four friends, some of them coming back, and nobody else
    if (this.ctx.getWebSockets().length > 9) return new Response('full', { status: 429 });
    const { 0: his, 1: mine } = new WebSocketPair();
    this.ctx.acceptWebSocket(mine);
    return new Response(null, { status: 101, webSocket: his });
  }

  webSocketMessage(ws, text) {
    return this.room.word(this.line(ws), text);
  }

  async webSocketClose(ws) {
    await this.room.gone(this.line(ws));
    ws.close();
  }

  webSocketError(ws) {
    return this.room.gone(this.line(ws));
  }

  async alarm() {
    if (this.ctx.getWebSockets().length) return this.ctx.storage.setAlarm(Date.now() + HOURS * 3600000);
    this.kept = null;
    await this.ctx.storage.deleteAll();
  }
}

export default {
  async fetch(request, env) {
    const code = new URL(request.url).pathname.match(/^\/v1\/room\/(\w+)$/)?.[1];
    if (!code || !CODE.test(code)) return new Response('Rimal', { status: code ? 404 : 200 });
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('websocket', { status: 426 });
    // every room costs something: nobody opens them by the hundred
    if (!may(DOOR, netOf(request.headers.get('cf-connecting-ip')))) return new Response('busy', { status: 429 });
    // the room is made close to the players: whoever is first asks for it
    return env.ROOMS.get(env.ROOMS.idFromName(code), { locationHint: env.HINT || 'me' }).fetch(request);
  },
};
