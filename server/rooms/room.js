// One room for two to four friends. It only passes their words on: the rules run on their phones (lib/core/team.dart,
// lib/core/versus.dart). It knows nothing of Cloudflare, so that room.test.js can play with it.
//
// A socket here is anything with send(text), close(code, why), seat (null until he has said who he is) and many (he knows rooms of
// four). The keeper has get() and put(room): the room has to be there again after Cloudflare let it sleep.
//
// Games up to build 21 know only rooms of two and get words without the seat of who said them. They keep such rooms among
// themselves. When an old and a new one meet, both are told that one of them has to update.

/// Letters of a code: none that look like another one.
export const CODE = /^[2-9A-HJKMNP-Z]{6}$/;
/// The longest word, and how many a phone may say: at once, and in a second. A duel needs about eight.
export const LONGEST = 8000, BURST = 80, A_SECOND = 25;
/// A room without anybody in it is forgotten after so many hours.
export const HOURS = 3;
/// So many friends, and so long the chair of one who is not there stays his when a fifth one comes.
export const SEATS = 4, HELD = 120000;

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

  /// Everybody but this seat.
  tell(seat, word) {
    for (const o of this.sockets()) if (o.seat !== null && o.seat !== seat) say(o, word);
  }

  async word(s, text) {
    if (typeof text !== 'string' || text.length > LONGEST) return s.close(1009, 'long');
    if (!this.may(s)) return s.close(1008, 'often');
    if (s.seat === null) return this.enter(s, text);
    if (!s.many) return this.tell(s.seat, text);
    if (text === '{"k":"bye"}') return this.leave(s);
    // everything else is for the others. The server writes down who said it, last, so that nobody can speak for somebody else
    if (/^{[^]+}$/.test(text)) this.tell(s.seat, `${text.slice(0, -1)},"f":${s.seat}}`);
  }

  /// A bucket that fills up again: whoever talks too much is put out.
  may(s) {
    const now = this.clock(), b = this.spent.get(s) ?? { left: BURST, at: now };
    b.left = Math.min(BURST, b.left + ((now - b.at) / 1000) * A_SECOND) - 1;
    b.at = now;
    this.spent.set(s, b);
    return b.left >= 0;
  }

  /// His first word: {k: 'in', key, who, v, new, seats}. The key is made by his phone and is the way back to his seat.
  async enter(s, text) {
    let j;
    try {
      j = JSON.parse(text);
    } catch {
      j = null;
    }
    if (j?.k !== 'in' || !KEY.test(j.key) || typeof j.who !== 'object' || !j.who || JSON.stringify(j.who).length > 300) return this.no(s, 'bad');
    const many = j.seats === SEATS, v = Number.isInteger(j.v) ? j.v : 0;
    let room = await this.keeper.get();
    if (!room) {
      if (!j.new) return this.no(s, 'none');
      room = { keys: [], who: [], v: [], away: [], seats: many ? SEATS : 2 };
    }
    const seats = room.seats ?? 2;
    let seat = room.keys.indexOf(j.key);
    if (seat < 0) {
      // he makes a room, and somebody else has this code already
      if (j.new && room.keys.some(Boolean)) return this.no(s, 'taken');
      seat = this.free(room, seats);
      if (seat < 0) return this.no(s, 'full');
    }
    if (many !== (seats === SEATS)) return this.differ(s, j.who, v, room, many);
    // friends with different rules cannot play: whoever comes last is told, and the others too
    if (many && room.keys.some((k, i) => k && i !== seat && room.v[i] !== v)) return this.differ(s, j.who, v, room, many);
    // the same phone again, and the server has not noticed yet that the old line is dead
    const old = this.at(seat);
    s.many = many;
    s.seat = seat;
    if (old && old !== s) old.close(4000, 'again');
    const same = room.keys[seat] === j.key && room.v[seat] === v && JSON.stringify(room.who[seat]) === JSON.stringify(j.who);
    room.keys[seat] = j.key;
    room.who[seat] = j.who;
    room.v[seat] = v;
    if (!same) await this.keeper.put(room);
    if (many) {
      say(s, { k: 'in', seat, all: room.keys.flatMap((k, i) => (k && i !== seat ? [{ f: i, who: room.who[i], there: !!this.at(i) }] : [])) });
      return this.tell(seat, { k: 'there', f: seat, who: j.who });
    }
    const other = this.at(1 - seat);
    say(s, { k: 'in', seat, there: !!other, who: room.who[1 - seat] ?? null, v: room.v[1 - seat] ?? 0 });
    if (other) say(other, { k: 'there', who: j.who, v });
  }

  /// A chair nobody has. When there is none: that of the one who has been away for longest.
  free(room, seats) {
    for (let i = 0; i < seats; i++) if (!room.keys[i]) return i;
    if (seats !== SEATS) return -1;
    const now = this.clock();
    const gone = room.keys.map((_, i) => i).filter((i) => !this.at(i) && now - (room.away?.[i] ?? now) > HELD);
    return gone.sort((a, b) => room.away[a] - room.away[b])[0] ?? -1;
  }

  /// His game and theirs have different rules. He does not sit down, and everybody hears why, in words that an old game knows too.
  differ(s, who, v, room, many) {
    const i = room.keys.findIndex(Boolean);
    this.tell(null, (room.seats ?? 2) === SEATS ? { k: 'old', who } : { k: 'there', who, v });
    if (many) return this.no(s, 'old');
    say(s, { k: 'in', seat: 1, there: true, who: room.who[i], v: room.v[i] });
    s.close(4001, 'old');
  }

  no(s, why) {
    say(s, { k: 'no', why });
    s.close(4001, why);
  }

  /// He leaves for good: his chair is free for another friend.
  async leave(s) {
    const seat = s.seat, room = await this.keeper.get();
    this.tell(seat, { k: 'bye', f: seat });
    s.seat = null;
    if (!room) return;
    for (const row of [room.keys, room.who, room.v]) row[seat] = null;
    await this.keeper.put(room);
  }

  /// The line of [s] is dead.
  async gone(s) {
    if (s.seat === null) return;
    // he may be back already on another one
    if (this.sockets().some((o) => o !== s && o.seat === s.seat)) return;
    if (!s.many) return this.tell(s.seat, { k: 'gone' });
    this.tell(s.seat, { k: 'gone', f: s.seat });
    const room = await this.keeper.get();
    if (!room) return;
    (room.away ??= [])[s.seat] = this.clock();
    await this.keeper.put(room);
  }
}
