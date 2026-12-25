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
(Durable Objects) would use up the free plan at about 3,600 players a day. Needs the owner's own account.

The rules of the game, compiled to JavaScript, can play a run again and check its points. That takes about
140 ms for a duel (measured in Node on the M1 Mac), and the free plan allows 10 ms for a request. So on the
free plan only friends see each other. The lists for countries and the world, and medals, need the paid plan
($5 a month), which checks the best runs before medals go out.

- ديوانية: a private group by code, with one table for the week. It works with four people, so it comes
  before teams and team war.
- Leaderboards, below. First for friends, then country and world, then the league of 30.
- Friends are called «ربعي» or «أصدقائي».
- No open chat, only ready phrases. Countries by name, not by flag: a flag can carry the Shahada.

### Leaderboards

The owner asked for lists by friends, country, world, medals and the Endless Road, with a reset every week
or month. Many lists make every list weak, so there are two, and medals.

| | The week | The month |
|---|---|---|
| Played on | the road of the day: 90 seconds, rules of a duel | the Endless Road |
| Counts | points; 3 tries a day, the best 5 days of 7 | furthest metres, any number of tries |
| Strength | the same for everybody | his own weapon and upgrades |
| Starts again | Sunday | first day of the month |
| Prize | medal | frame of the month |

**Online for the page for testers since 25 December 2026** (free plan, an account that only the game uses): the friends'
lists of the week and the month, groups with a link (`#g=CODE`), medals, and the server in `server/`. A game built
without the address of the server shows nothing of it. Country, world and the frame of the month come later.

- The week is for skill, the month for those who play a lot. Both are behind the button «ربعي»
  with three tabs: week, month, 1 against 1.
- Like the lists of Brawl Stars, Angry Birds and Board Kings: place, picture, name, one number, "invite" after the last
  friend. A tap opens the profile: furthest metres, medals of all his groups, stars, duels won.
- A counted try begins when he taps Play. Leaving or restarting uses it and brings no points, and the pause
  screen says so. Practice on the same road is free and counts nothing.
- The friend whose points of today are the next to beat walks beside him; when nobody is ahead, he himself in
  his best try.
- Medals of friends: the first three, but only places with somebody behind them. Alone there is none, and two
  players have one.
- Days go by the phone; the server takes a day until a day after its week ended, and gives the medals then.
- Nobody signs up. The game makes a number and a secret for itself when he joins his first group. The server
  knows his chosen name, his look and his points, and he can delete all of it in the game.
- Views of both: ربعي first, my country, the world. Always the two above and the two below him, with what is
  missing to pass the next one. World: the first ten and his own place.
- Medals in the lists of country and world: best 5% gold, next 15% silver, next 30% bronze; the first three while fewer than 20 play. Lists
  start again, medals stay in the profile.
- Countries: average of their best 20 players, from 20 players on. He chooses his country. Names, no flags.
- Headshots in a row and duels won are records in the profile, not lists. Duels won would be easy to fake
  between two friends.
- As soon as strangers see each other's names, Apple's rule 1.2 asks for a word filter, a way to report and
  to block, and a contact address.

Why 3 tries: computer players (skill 0.8 against 0.6) played a week 6,000 times. When the weaker one had
30 tries a day and the better one 3, the better one won 0% of the weeks by metres and 8% by duel points. With
3 tries for both and the best 5 days of 7, he won 64% by metres and 84% by points. Missing two days costs
almost nothing (85% with all seven days).
