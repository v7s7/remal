# Playing against each other

What we build so that friends compete, in this order, and why. Nothing here may cost money.

## The rule

At first only a few people play. So what is fun with two players comes first, and what needs
hundreds (leagues, countries) comes last. An empty ladder looks dead.

## 1. The duel in a link (no server, no account)

- 90 seconds, the same road and enemies, the same weapon and strength for both (`duel.dart`). Heroes
  differ only in looks. Most points win: an enemy is worth 10 to 100, a headshot counts double, and
  headshots in a row up to double again. One Second Wind each. Who falls keeps his points.
- A run is only the aim of every shot and the powers he chose. That is about 220 letters, so it fits in
  the link: `<page>#d=<code>`. The other phone plays it again by the same rules, so points cannot be
  written in by hand.
- The friend's archer walks beside the player, see-through. He is a second `Sim` (`Rival`), one step for
  one step (`duelStep`, 1/120 s, always the same).
- The page opens the duel at once in the browser. In the app he pastes the link.
- Nobody there? Ten trainers, clumsy to sharp. They are computer players and the game says so.
- `duelRules` is the version. Raise it when a number changes; `test/duel_test.dart` notices.

## 2. Alone, every day

- Days in a row: one gift a day, and two rest days that protect the row, free, never for sale.
- A lost run says how close it was, only when it is true.
- Frames for the profile: earned (trainers, days in a row), never by chance. The three cloth frames are
  the owner's own pictures (`art/raw/frames`).
- The daily result as a few plain signs for WhatsApp, which do not give anything away.

## 3. Ramadan (expected about 8 February 2027)

A night road with lanterns and a frame for the month. Decoration only, no acts of worship. Ask the
owner first.

## 4. With a server, still free

Cloudflare Workers, Durable Objects and D1: no card is needed, and over the limit it stops until the
next day and sends no bill. Enough for about 3,000 players a day. The rules of the game, compiled to
JavaScript, can check the points there. Needs the owner's own account.

- ديوانية: a private group by code, with one table for the week. It works with four people, so it comes
  before teams and team war.
- Friends, the weekly table (duel, score, headshots in a row), then the league of 30, then countries.
- Friends are called «ربعي» or «أصدقائي».
- No open chat, only ready phrases. Countries by name, not by flag: a flag can carry the Shahada.
