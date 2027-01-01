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
- Pictures inside the frame: ten for gold, six for a deed (`lib/core/faces.dart`). The server hands them to
  friends since 26 December 2026. In builds before 12 friends still see the head of the hero.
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
free plan nobody checks points. Lists of points for strangers, and medals in them, need the paid plan ($5 a month), which
checks the best runs before medals go out. The lists of stars for countries and the world do not: see below.

- ديوانية: a private group by code, with one table for the week. It works with four people, so it comes
  before teams and team war.
- Leaderboards, below. First for friends, then country and world, then the league of 30.
- Friends are called «ربعي» or «أصدقائي».
- No open chat, only ready phrases. Countries with name and flag (the owner asked for flags on 26 December 2026). Saudi
  Arabia and Iraq get a palm tree in place of the holy words.

### Login and saved progress (built; the server is ready since 25 December 2026)

The owner left the choice to Claude on 25 December 2026. Why: progress is only on the phone. Who deletes the game or buys
a new phone starts from zero, and loses his groups and medals.

- **Nobody has to sign in.** The game starts as before. One button in the profile, "Save my progress" («احفظ تقدمك»), a line in
  the settings, and after the third level (before 30 December 2026: after the first boss; a tester found that too late) a small window that asks and goes away with "Later", at most three times. Apple's rule 5.1.1 also wants a game
  without a wall at the door.
- **Apple and Google, no email and password.** On the iPhone both (rule 4.8: who offers Google must offer an equal private
  way, and that is Apple), on Android Google. Passwords need emails, resets and support. On the web page both (next part).
- **No Firebase.** The phone gets a signed letter from Apple or Google, and our own server checks it with their public
  keys: 0.06 ms on the M1, of 10 ms allowed. One service instead of two, and no limit of monthly players.
- **We keep** a SHA-256 of the number Apple or Google gives this game for him, and his save (1 to 3 KB). No email and no real
  name. 500 MB on the free plan is enough for more than 100,000 saves. The secret of the lists, the language and the
  sound settings never leave the phone.
- **When it saves:** two minutes after a change, and at once when he puts the phone away. That is about two questions to
  the server for a short visit.
- **Two phones:** every save has a number that grows by one. A phone that has nothing new takes the newer save at once,
  but never during a run. When both have something new he sees both (stars, metres, gold) and chooses. Never merged in
  silence. A save of a newer game (more levels) is not opened by an older one: "Update the game first".
- **Sign out** saves first, and his progress stays on the phone. The server forgets the secret of this phone. **Sign out my
  other phones** is for a phone he lost or sold: its secret opens nothing any more, and it goes on as a game without a login (older
  builds too). Up to build 13 signing out was only on the phone. **Delete my account and data** removes login, save, groups
  and medals from the server, and tells Apple. The game on the phone goes on.
- **A stolen letter opens nothing.** The phone makes a number for every try; its SHA-256 is signed into the letter of Apple or
  Google, and only our server hears the number itself. Builds up to 13 send none with Google, and those letters are still taken.
  When nobody plays them any more, take that exception out of `server/login.js`.
- Code: `lib/app/cloud.dart` (saving), `lib/app/sign_in.dart` (the windows of Apple and Google), `lib/ui/keep_page.dart`,
  `server/login.js`. Tests: `test/login_test.dart`, `server/login.test.js`. Pictures: `SET=login`.

**On the web page** (the owner, 28 December 2026: "how to treat them like real users"; on since the same day, after his yes). Without a login a web player is a player like any
other: he has his name, his friends, his country and the live rooms. But all of it is only in this browser, and Safari throws away what a page
has stored when nobody opens it for seven days. With the login he is the same player on his phone and on the page.

- The page itself goes to Google or Apple and comes back with the signed letter behind the # of its address (`lib/app/away.dart`). So no script of
  Google or Apple is loaded for everybody, no window can be blocked, and Google is asked only for `openid`: no name and no email.
- The letter leaves the address before the game starts (`web/index.html`). Only the answer to the question this browser asked counts, for a
  quarter of an hour: a link that somebody else has made signs nobody in.
- Inside Instagram, Snapchat and the like Google lets nobody in: there its button is missing.
- Deleting the account on the page removes everything here, but Apple does not hear of it: that would take one more way to Apple and back.
- Try it on this computer: `node server/dev.js 8787 login`, a page built with `--dart-define=HOOK=true --dart-define=API=http://localhost:8787
  --dart-define=GOOGLE_WEB=pretend --dart-define=APPLE_WEB=pretend`, and `?screen=account&login=http://localhost:8787/pretend` in its address.

How it was switched on (a new address of the page needs all of it again, and each step the owner's yes):

1. Google: in the project `rimal-2`, at the client id for the web, enter `https://v7s7.github.io/remal/` as an "authorized redirect URI" (exactly
   like this, with the last `/`). The server knows this id already. Then its id as `GOOGLE_WEB` in `tool/site.js`.
2. Apple: a Services ID (`com.rimal.rimal2.web`) that belongs to the app, with the domain `v7s7.github.io` and the same address as "return URL". The
   server gets it as the second one in `APPLE_IDS` (the app's own has to stay first) and is put online again. Then the id as `APPLE_WEB` in `tool/site.js`.
3. `node tool/site.js publish`.

How it was switched on, on 25 December 2026:

1. Apple, done: "Sign in with Apple" for the app, the profile `Rimal2 AppStore Login`, `ios/Runner/Runner.entitlements`, and a key
   for telling Apple about a deleted account. The key is outside the repo and a secret of the server. Apple does not say
   whether it is right before a real player deletes a real account: try that once.
2. Google, done: the free Google Cloud project `rimal-2` has a client id for the server (web), one for the
   iPhone (reversed in `ios/Runner/Info.plist`, `CFBundleURLTypes`) and four for Android: our upload key and the three keys
   Google Play signs with (normal, quantum-safe, and the first one). A new signing key needs a new id. The login is open for
   everybody ("In production"), without a review: the game asks for nothing but who he is. **Open:** Google's window does not
   show the name "Rimal" yet. For that, "Verify branding" wants proof that the domain of the page is ours (Search Console) and a
   link to the privacy page on the first page.
3. The server, done: the new tables, `APPLE_IDS`, `GOOGLE_IDS`, the secrets of Apple's key (`server/README.md`).
4. The build commands get the switches below. Without them the button is not there. The ids are not secrets.
5. The page with the privacy rules and the way to delete is online: https://v7s7.github.io/remal/privacy.html (`web/privacy.html`,
   put there by `tool/site.js publish`). When the server stores something new, that page changes too. **Open:** the answers
   about data in both stores.
6. Proved on 26 December 2026 with build 10 on a real iPhone: the login with Apple, and his progress is on the server.
   **Open:** the login with Google (none on the server yet), getting the progress back on a second phone or after a new
   install, and the deletion of a real account.

```
iPhone:   --dart-define=APPLE_LOGIN=true
          --dart-define=GOOGLE_IOS=362898747847-icsne1j6v35esemrr9on5q6pcs23qark.apps.googleusercontent.com
both:     --dart-define=GOOGLE_WEB=362898747847-uo7f4rolruaq67rsj1g8p30m3igvspv0.apps.googleusercontent.com
```

The address players see is a Google Group of the game. Its mail goes to the owner.

### Before many players come

The first five are online since 26 December 2026.

- **Limits** (`server/limits.js`): in a minute 20 new players from an address, 40 questions from a phone, 300 from an address. Many
  phones of a mobile network share an address, so its two numbers are far above what they need. Who comes too often hears "Many
  players right now. Try again in a minute" and loses nothing. New players are counted exactly, in the database, without their
  address. The other two are rough: Cloudflare runs many copies of the server and each counts alone, so about ten times as much
  gets through. Cloudflare's own counters for Workers were tried first on the live server and refused nobody.
- **What that does not stop:** a refused question still counts for the 100,000 of the day, because our program has to start to
  refuse it. Somebody with a small program can still use them up; then lists and saves stop until 00:00 UTC (3:00 in Bahrain),
  and the game itself goes on. Only a web address of our own stops him earlier, with a rate limiting rule in front of the server (the free
  plan has one such rule). The address costs about $10 a year. The owner decides.
- **Bodies** of more than 48,000 bytes are not read to the end.
- **Reports** count only from who has been here for three days and has ten stars, and five a day from each.
- **Players who never had anything** (no star, metre, group or login) are swept away after a month, once a week.
- **Copies:** the database can go back to any minute of the last 7 days (free plan), and `server/backup.mjs` keeps the last eight
  weekly copies on the Mac, outside the repo.
- Before strangers see each other (Apple's rule 1.2): the word filter, reporting (it also hides the name on his own phone), a contact
  address (settings, "Write to us") and the text of the privacy page (`web/privacy.html`) are built. The page goes online with
  `tool/site.js publish`, before the lists are switched on.
- Web address of our own, and the $5 plan before points of strangers bring medals.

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
without the address of the server shows nothing of it. The frame of the month comes later.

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
- Later, for points of strangers: medals for the best 5% (gold), the next 15% (silver) and the next 30% (bronze). Lists start
  again, medals stay in the profile.
- Headshots in a row and duels won are records in the profile, not lists. Duels won would be easy to fake
  between two friends.
- As soon as strangers see each other's names, Apple's rule 1.2 asks for a word filter, a way to report and
  to block, and a contact address.

### Countries and the world (online since 26 December 2026)

The owner chose it on 26 December 2026: four tabs (friends, my country, the world, the countries) and a match of two countries
every week. The score is the number of stars. Since 1 January 2027 the same lists
also by the furthest metres on the Endless Road (`far` in the answer, no new table or column). Code: `server/world.js`, switch: `WORLD` in `server/wrangler.toml`.

- **His stars:** three for a level, one for its medal on hard, three a day from the Daily Challenge. The server takes
  at most 280 and three for every day since 25 December 2026, with one day more because a phone may already be in tomorrow.
- **He chooses his country**, the first time at once, then once in 30 days. Without one he sees the lists and is in none.
- **Countries:** the average of their best 20 players, from 20 players on. Until then the page says how many are missing.
- **The match:** new stars since Sunday, the average of the best 20 of each side. Neighbours in strength, never the same pair
  two weeks in a row when there are others, and with an odd number another one rests every week. A country that reaches 20
  in the middle of a week waits for a second one or for Sunday. Stars he brings along (first visit, new country) are not new.
- **Names** of strangers go through a word filter, in Arabic and English. Three reports about the same name hide it from
  everybody else until the owner has looked (`server/names.js`). A report counts only from somebody who has really played.
- **Cheating.** The phone sends its own stars, and nobody plays the runs again, on no plan. Stopped: more stars than the game
  has; more than 90 new ones a day (three days together after a pause); winning the same stars twice; bringing stars to another
  country; one player in two countries. Not stopped: a changed game that sends the full number: it stands at the top
  after two to four days. Somebody who makes many players: 20 of them carry a small country. So these lists bring no gold and
  no medals.
- **Free plan or $5?** The star lists can start on the free plan. A finished list is stored and holds for ten minutes, his place
  comes from the number of players with more stars, and nobody is counted again when somebody looks.

| Measured with Cloudflare's own engine on the Mac | rows read | rows written |
|---|---|---|
| a sync, without groups | 5 to 7 | 0, or 1 when he has new stars (as before) |
| a look without a country | 3 to 4 | 0 |
| one count of all lists, for every player with a country (before the lists of the road; two more questions since then, not measured again) | about 5 | one for each country with news |

All counts together read at most 2 of the 5 million free rows a day. Up to about 2,800 players with a country the lists are
new every 10 minutes, with 10,000 every 35 minutes, with 100,000 every 6 hours. What ends first is the number of requests, as
before: about 6,600 players a day with 15 requests each, then the rows written (about 8,300 with 12). Our own part takes
0.3 ms of the 10 allowed, a count 2.5 ms (M1, 100,000 players; Cloudflare's computers may need two or three times that). The
$5 plan is for more players than that, not for honest stars.

Why 3 tries: computer players (skill 0.8 against 0.6) played a week 6,000 times. When the weaker one had
30 tries a day and the better one 3, the better one won 0% of the weeks by metres and 8% by duel points. With
3 tries for both and the best 5 days of 7, he won 64% by metres and 84% by points. Missing two days costs
almost nothing (85% with all seven days).

## 6. Friends in one room, live: one team, everybody for himself, or 2 against 2 (built 26 December 2026, the server is online since 27 December)

The owner wanted a team: "one goes in with another one, and both play together", smooth and without lag when they shoot.
The button stays hidden in every build without the address of the rooms (`ROOMS`, `roomsAddress` in
`lib/app/together.dart`).

**How it plays.** Both walk the same endless road, the friend 46 units behind, each with his own weapon, upgrades, gear and
hero (since 28 December 2026; before, the same for both). Nobody is weaker than with level 4, and whoever is much weaker is lifted to half
the strength of the other (`teamLift`). A room has a code of six letters; the invite is a link with it
(`#t=CODE`). No strangers, no chat. Both choose their power at the same moment while the run waits, 6 seconds at most
(`teamChoose`), then the first card counts. Kills are counted for each, the way for both. When an enemy gets through,
the run is over for both. No gold on the way, no medals, nothing for the lists: only "best together", kept on the phone for the
last 30 friends. Both ways of the room pay the online prize (`Profile.payOnline`): three games a day, the first one double, the same for both, as large as his own upgrades make it (`dayWorth`). Each phone counts
its own day and the server knows nothing of it, so it can only be gold, which no list shows.

**Why nobody sees lag.** Only what the two hands do goes over the line: the aim of every shot, the chosen powers and when a big strike begins, never
a place of an enemy. Each phone plays the whole run itself (`lib/core/team.dart`):

- `sure` is the run as far as the hands of both are known, `now` is the one on the screen. His own shot leaves at once.
- What the friend shot a moment ago arrives late. Then `now` starts again from `sure` and plays the last moments once more,
  in the same picture (`Sim.take`). An enemy slides to his new place, a hit that nobody saw is drawn late, and
  somebody who fell too early stands up again, which is rare (the table).
- Every few seconds both compare a number of the whole run (`Sim.print`). If it differs, the game says so.

| One way, phone to phone | Kills taken back of about 3000 | Same run on both phones |
|---|---|---|
| 30 ms | 0 | 8 of 8 |
| 60 to 200 ms | 2 | 24 of 24 |
| 300 ms | 18 | 8 of 8 |

**When a line breaks.** After 10 seconds the other one goes on alone (60 when the friend pressed pause, or when his phone
still talks but his game stands still); from then on
nobody waits for the friend, and the enemies have the health for one. The friend comes back by playing the
missed part of the run in fast motion from the words of the other one. An app that was closed completely cannot come back
into its place: the key to it is only in the memory. Every word says how much was sent before it, so a lost one is noticed
and said again.

**The enemies** have 3 times the health when both are equally strong (`teamHp`), less when they are not. Two bots then come about
965 m, one of them alone about 520.

**What makes it a team** (27 December 2026). When both hit the same enemy within 0.35 s, the second hit is 60% stronger
(`pairMore`, once in six seconds for one enemy), and the result counts these hits. A small button at the left edge has four fixed
signs (`TeamPlay.signs`: «كفو!» «يلا!» «انتبه!» «الراس!»), seen over the hero on both phones for two seconds, one in 1.5 s
at most; that is all they can say. Both have the big strike of their hero (28 December 2026). It begins a tenth of a second after the button (`teamCall`),
so that the other phone hears of it in time and nothing has to be taken back; two that begin within 1.5 s fall together and hurt 60% more. One tap on "invite" makes the room and opens the list of whom to send it to. They
walk forward or back together: the phone that chooses the road puts it into the number of the road (`teamBack`).

**The room stays** (28 December 2026). The owner had sent an invite, went to change his gear, and came back into a new room. Now there is one room until
«إلغاء الغرفة»: it is kept while he is on other pages or plays a level, and the phone remembers it for three hours (`_keepRoom` in `app.dart`), as long as the server does. The key to
his seat is made from a secret of the phone and the code (`roomKey`), so he sits on his own chair again. A sign on every page says «1 من 2» or «2 من 2». Two friends of
one group need no code: theirs is made from the group and both numbers (`pairRoom`), so whoever taps first waits for the other. All of it works with the server as it is.

**Against each other, live** (`lib/core/versus.dart`, 28 December 2026; since 31 December for two to four, and two against two: `four-friends.md`). Each phone plays its own road, equal
for all whatever they own, so nobody ever waits for the line while he plays. The aims, the powers and the big strikes go to the other phones, which play them again, as soon as they come
(before, words went out every 0.2 s and he was shown another quarter of a second later: that was the delay the owner felt). The points are counted there and never told. Four headshots in a row send an enemy to the other one (`Sim.sends`). His own phone sees that in the friend's run and decides at
which step the enemy comes (1.6 s later, `Sim.comes`); that step goes back over the line, so both phones let him come at the same moment of the same run. All choose their powers at the same moments, so nobody runs ahead. It ends when all are through. Who leaves has lost; when a line breaks for 15 seconds (60 with
a pause), nobody has won.

**What four of them cost.** Every shot goes out at once, about 8 words a second for each phone, so a game of 90 seconds with four is about 150 requests of the 100,000
a day, and a room says each word to three others, which costs nothing.

**What it costs: nothing, up to a point.** A phone says about 5.4 words a second. Cloudflare counts 20 incoming words of a
socket as one request, and outgoing ones not at all, so a run of ten minutes is about 325 of the 100,000 free requests a
day: about 300 runs a day. If a room counts as awake the whole time (75 GB-s of 13,000), it is about 170. At the
limit the rooms answer with an error until midnight UTC and the game says "Connecting". Durable Objects have a limit of
their own, so the lists go on; only entering a room counts for both. Before a big number of players the owner decides about the
paid plan.

Tried on 26 December 2026 with two real pages of the game and the Worker in Cloudflare's own program on this computer: 120 and
300 ms from one to the other, the same run on both to the end, 60 pictures a second.

**Online since 27 December 2026** (`https://rimal-rooms.rimal2.workers.dev`), after the owner's yes: `measure.mjs` from Bahrain says
about 150 ms from phone to phone. The privacy page has a line about it, and the apps get the address with `ROOMS` from build
14 on. The page for testers has no rooms yet, so the link in an invite opens an old page there: the friend writes the
code in the app. Two real phones on two networks have not been tried yet.

## 7. What the owner sets while they play (27 December 2026)

He wanted to try two ways of walking on all phones at once, and to see how many play.

- **Decided on 1 January 2027: everybody walks forward.** The card is gone from the page, the app no longer listens to `walk`, and the server knows only `ahead`, for older builds.
- **The setting.** `GET /v1/now` answers how the game is set (`SETTINGS` in `server/live.js`; now only `walk`, and only `ahead`). A phone
  asks when the game opens, when it comes back, before a run and about every two minutes during one, and keeps the last answer
  (`lib/app/live.dart`). With more than 1,200 phones a day they ask less often, so that this never takes more than a third of
  the free plan. A new setting: one line in `SETTINGS`, one in `Live`, one card on the page.
- **His page** («التحكم», `lib/ui/admin_page.dart`): it stands in the settings of whoever is an admin and signed in; without a login five taps on the version open it. Who may use it is decided by the server
  alone: the table `admins`. `node server/admin.js code` prints a code that makes one player an admin, once, within 30 days;
  only its hash is stored. "Try it on my phone" changes his own phone until the app is closed.
- **The numbers** are only totals: with its first question of a day a phone says that it is there, for the first time of the week,
  the month or ever, and which build it is. The table `counts` holds no number of a player, and no address. Somebody who wants
  to can send wrong numbers, so they are for him to look at and decide nothing by themselves.
