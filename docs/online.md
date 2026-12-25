# Playing against each other

What we build so that friends compete, in this order, and why. Nothing here may cost money.

## The rule

The owner wants many players later. At first only a few people play, so what is fun with two players
comes first, and what needs hundreds (leagues, countries) comes last. An empty ladder looks dead.

How it grows: every duel a player sends is an invitation, and the friend plays in the browser without
installing anything. That needs no server, so a thousand duels cost the same as one.

## 1. The duel in a link (built)

- 90 seconds, the same road and enemies, the same weapon and strength for both (`duel.dart`). Heroes
  differ only in looks. Most points win: an enemy is worth 10 to 100, a headshot counts double, and
  headshots in a row up to double again. One Second Wind each. Who falls keeps his points.
- A run is only the aim of every shot and the powers he chose. That is about 220 letters, so it fits in
  the link: `<page>#d=<code>`. The other phone plays it again by the same rules, so points cannot be
  written in by hand.
- The friend's archer walks beside the player, see-through. He is a second `Sim` (`Rival`), one step for
  one step (`duelStep`, 1/360 s, which fits screens with 60, 90 and 120 pictures a second). 30 of 30
  duels came out the same on the Mac and in a browser; iPhone against Android is not tested yet.
- The page opens the duel at once in the browser. In the app he pastes the link.
- Nobody there? Ten trainers, clumsy to sharp. They are computer players and the game says so.
- `duelRules` is the version. Raise it when a number changes; `test/duel_test.dart` notices. Then run
  `tool/trainers.dart` again. Old links and old apps then say "update the game", so change the numbers
  of a duel rarely once the game is in the stores.

## 2. Alone, every day (built, except the signs for WhatsApp)

- Days in a row: one gift a day, and two rest days that protect the row, free, never for sale.
- A lost run says how close it was, only when it is true.
- Frames for the profile: earned (trainers, days in a row), never by chance. The three cloth frames are
  the owner's own pictures (`art/raw/frames`).
- The daily result as a few plain signs for WhatsApp, which do not give anything away.

## 3. Ramadan (expected about 8 February 2027)

A night road with lanterns and a frame for the month. Decoration only, no acts of worship. Ask the
owner first.

## 4. Before the stores

- An own web address, bought by the owner. Links that people sent, and the saves of the browser, hang
  on the address: after the release it must not change again.
- Links that open the app itself need a file on that address with the Apple team in it. It is served
  from there, never from this repo.
- A new personal Google Play account must first run a closed test with at least 12 testers for 14 days.

## 5. With a server

Cloudflare Workers and D1. Free plan: 100,000 requests a day, no card, and over the limit it stops until
the next day and sends no bill. Later the paid plan: about $20 a month at 100,000 players a day
(calculated from their prices in December 2026 with 15 requests, 12 rows written and 300 read for each
player; without storage and without live matches). Matches stay recorded runs: they never lag, and live ones
(Durable Objects) would use up the free plan at about 3,600 players a day. The rules of the game, compiled
to JavaScript, can check the points there. Needs the owner's own account.

- ديوانية: a private group by code, with one table for the week. It works with four people, so it comes
  before teams and team war.
- Friends, the weekly table (duel, score, headshots in a row), then the league of 30, then countries.
- Friends are called «ربعي» or «أصدقائي».
- No open chat, only ready phrases. Countries by name, not by flag: a flag can carry the Shahada.
