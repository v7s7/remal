// One room for two friends who walk one road together. It only passes their words on: the rules run on
// both phones (lib/core/team.dart). It knows nothing of Cloudflare, so that room.test.js can play with it.
//
// A socket here is anything with send(text), close(code, why), and seat (null until he has said who he is).
// The keeper has get() and put(room): the room has to be there again after Cloudflare let it sleep.

/// Letters of a code: none that look like another one.
export const CODE = /^[2-9A-HJKMNP-Z]{6}$/;
/// The longest word, and how many a phone may say: at once, and in a second. A run needs five.
export const LONGEST = 8000, BURST = 80, A_SECOND = 25;
/// A room without anybody in it is forgotten after so many hours.
export const HOURS = 3;

const KEY = /^[a-z0-9]{20}$/;
const say = (s, word) => {
  try {
    s.send(typeof word === 'string' ? word : JSON.stringify(word));
  } catch {
    // it closes in this moment
  }
};

export class Room {
  /// [sockets] gives all that are open now.
  constructor(keeper, sockets, clock = Date.now) {
    Object.assign(this, { keeper, sockets, clock, spent: new WeakMap() });
  }

  at(seat) {
    return this.sockets().find((s) => s.seat === seat);
  }

  async word(s, text) {
    if (typeof text !== 'string' || text.length > LONGEST) return s.close(1009, 'long');
    if (!this.may(s)) return s.close(1008, 'often');
    if (s.seat === null) return this.enter(s, text);
    // everything else is for the friend
    const other = this.at(1 - s.seat);
    if (other) say(other, text);
  }

  /// A bucket that fills up again: whoever talks too much is put out.
  may(s) {
    const now = this.clock(), b = this.spent.get(s) ?? { left: BURST, at: now };
    b.left = Math.min(BURST, b.left + ((now - b.at) / 1000) * A_SECOND) - 1;
    b.at = now;
    this.spent.set(s, b);
    return b.left >= 0;
  }

  /// His first word: {k: 'in', key, who, v, new}. The key is made by his phone and is the way back to his seat.
  async enter(s, text) {
    let j;
    try {
      j = JSON.parse(text);
    } catch {
      j = null;
    }
    if (j?.k !== 'in' || !KEY.test(j.key) || typeof j.who !== 'object' || !j.who || JSON.stringify(j.who).length > 300) return this.no(s, 'bad');
    let room = await this.keeper.get();
    if (!room) {
      if (!j.new) return this.no(s, 'none');
      room = { keys: [], who: [], v: [] };
    }
    let seat = room.keys.indexOf(j.key);
    if (seat < 0) {
      // he makes a room, and somebody else has this code already
      if (j.new && room.keys.length) return this.no(s, 'taken');
      if (room.keys.length > 1) return this.no(s, 'full');
      seat = room.keys.length;
    }
    // the same phone again, and the server has not noticed yet that the old line is dead
    const old = this.at(seat);
    s.seat = seat;
    if (old && old !== s) old.close(4000, 'again');
    const v = Number.isInteger(j.v) ? j.v : 0, same = room.keys[seat] === j.key && room.v[seat] === v && JSON.stringify(room.who[seat]) === JSON.stringify(j.who);
    room.keys[seat] = j.key;
    room.who[seat] = j.who;
    room.v[seat] = v;
    if (!same) await this.keeper.put(room);
    const other = this.at(1 - seat);
    say(s, { k: 'in', seat, there: !!other, who: room.who[1 - seat] ?? null, v: room.v[1 - seat] ?? 0 });
    if (other) say(other, { k: 'there', who: j.who, v });
  }

  no(s, why) {
    say(s, { k: 'no', why });
    s.close(4001, why);
  }

  /// The line of [s] is dead.
  gone(s) {
    if (s.seat === null) return;
    // he may be back already on another one
    if (this.sockets().some((o) => o !== s && o.seat === s.seat)) return;
    const other = this.at(1 - s.seat);
    if (other) say(other, { k: 'gone' });
  }
}
