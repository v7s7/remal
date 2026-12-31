# The server of the lists

Plain JavaScript, nothing to install. The rules are in `docs/online.md`.

| File | What it is |
|---|---|
| `lists.js` | The friends: groups, the list of the week and of the month, medals. |
| `world.js` | The strangers: his country, the world, the countries, the match of the week, reports. Off without `WORLD = "on"`. |
| `lands.js`, `words.js` | The codes of all countries, and the word filter for names. |
| `worker.js` | What Cloudflare starts: it hands every request to `lists.js`. |
| `login.js` | Checks the signed letters of Apple and Google, and tells Apple when an account is deleted. |
| `pretend.js` | Stands in for Apple and Google on this computer (`node server/dev.js 8787 login`). |
| `schema.sql` | The tables. |
| `d1.js`, `dev.js` | The same server on this computer, with the SQLite of Node (24 or newer). |
| `crowd.js` | 401 made-up players in 13 countries for the server on this computer, never for a real one. |
| `../tool/many.dart` | About 180 made-up phones with the real code of the app: twelve days on a bad connection, every list compared each evening (`flutter test tool/many.dart`). |
| `limits.js` | How often a phone and an address may ask. |
| `live.js` | What the owner sets for all players while they play, his page, and how many phones come (`docs/online.md`, part 7). |
| `admin.js` | Makes a code for his page, shows who is an admin, and takes one away. |
| `names.js` | Shows the names that are hidden, and keeps them or takes them away. |
| `backup.mjs` | The weekly copy of the live database on the Mac. |
| `lists.test.js`, `login.test.js`, `world.test.js`, `safety.test.js`, `live.test.js` | Its tests. |

## On this computer

    node --test "server/**/*.test.js"
    node server/dev.js 8787
    dart run tool/friends.dart            four computer friends, prints #g=CODE
    flutter build web --dart-define=HOOK=true --dart-define=API=http://localhost:8787
    node tool/serve.js 8321

Then open `http://localhost:8321/?lang=ar&fresh=1&tutorial=0#g=CODE`.

With the lists of countries and world, and test players in them:

    node server/dev.js 8787 build/world.db on      (or WORLD=on before the command)
    node server/crowd.js

## Online

It runs at `https://rimal-lists.rimal2.workers.dev` since 25 December 2026. The database is in Marseille and the server
beside it (`[placement]`); one answer takes about a third of a second from Bahrain. After a change of `lists.js`:
the tests, `export XDG_CONFIG_HOME=~/.config/rimal-cloudflare`, `npx wrangler whoami`, `npx wrangler deploy`. A new column
or table comes first, with `npx wrangler d1 execute rimal-lists --remote --command "ALTER TABLE …"`.

### The picture in the frame (online since 26 December 2026)

`face` is the picture a player chose for his profile (its number in `lib/core/faces.dart`, 0 for the head of his hero). The
live database has the column and the live server knows it. A phone with an older build sends no picture: it counts as 0. In
the first two or three minutes after a deploy answers can still come from the old server: wait before a test. The command that made the column, for
the order of the next one (the column first, then the deploy):

       npx wrangler d1 execute rimal-lists --remote --command "ALTER TABLE players ADD COLUMN face INTEGER NOT NULL DEFAULT 0"

### Safe against small programs (online since 26 December 2026)

The limits, the reports that count, the sign-out and the weekly sweep are on the live server. The table `doors` of `schema.sql`
was made before the deploy. Tried with players of our own, who are deleted again: 41 new players in a row from one address, of
whom 20 got in that minute; a phone that was refused after about 400 questions; three invented players whose reports hid nobody.

### The owner's page (online since 27 December 2026)

Three new tables of `schema.sql` (`settings`, `admins`, `counts`) came before the deploy: `node server/backup.mjs now`, then
`npx wrangler d1 execute rimal-lists --remote --file schema.sql`, which only makes what is missing, then `npx wrangler deploy`.

    node server/admin.js              who is an admin
    node server/admin.js code         a code for the page, good for one player and 30 days
    node server/admin.js out ID       he is none any more

## The rooms (`server/rooms`, online since 27 December 2026)

Where two to four friends meet (`docs/online.md`, part 6, and `docs/four-friends.md`). A Worker of its own, without a database: every room is
one Durable Object that passes words from one phone to the other and sleeps while nobody talks. It knows who sits where
(a secret key for each seat), nothing about the game, and forgets a room after three hours.

| File | What it is |
|---|---|
| `room.js` | The rules of a room, plain JavaScript. |
| `worker.js` | What Cloudflare starts. |
| `room.test.js` | Its tests. |
| `measure.mjs` | Asks a running server whether all of it works, and how long a word takes. |
| `../../tool/slow.js` | A slow or broken connection for tests on this computer. |

    node --test server/rooms/room.test.js
    cd server/rooms && npx wrangler dev --local --port 8790
    node server/rooms/measure.mjs ws://localhost:8790
    node tool/slow.js 8791 8790 60
    flutter build web --dart-define=HOOK=true --dart-define=ROOMS=ws://localhost:8790

Then two pages play without a hand on them: `http://localhost:8321/?rooms=ws://localhost:8791&room=new&bot=0.6&tutorial=0`, and with
the code from its console `…&room=CODE&bot=0.5`. When a run ends, both consoles tell the same number behind `print`. With `&against=1` on every page they play each for himself (two to four pages), with `&against=2` two against two (four pages), and
each console tells the points of all.

A room takes four phones of the same version. Those with a version from before 31 December 2026 (they do not say `seats: 4`) keep rooms of two.

After a change, only after the owner says yes: `cd server/rooms`, `export XDG_CONFIG_HOME=~/.config/rimal-cloudflare`, `npx
wrangler whoami`, `npx wrangler deploy`, then `measure.mjs` with the new `wss://` address, and
`--dart-define=ROOMS=wss://…` in the build commands of the apps and in `tool/site.js`.

## The login

Without these settings the server lets nobody sign in, and everything else works.

| Setting | Where | What |
|---|---|---|
| `APPLE_IDS` | `[vars]` in `wrangler.toml` | the bundle id of the app, always first, then the Services ID of the web page |
| `GOOGLE_IDS` | `[vars]` in `wrangler.toml` | the client ids of Google, with commas: web and iPhone |
| `APPLE_KEY`, `APPLE_KEY_ID`, `APPLE_TEAM` | `npx wrangler secret put …`, never in the repo | the key for telling Apple about a deleted account. Without it he is deleted all the same, only Apple does not hear it |

The first time: the three new tables of `schema.sql` (`logins`, `phones`, `saves`) before the deploy. The file only makes
what is not there yet: `npx wrangler d1 execute rimal-lists --remote --file schema.sql`.

## The countries and the world

On since 26 December 2026, after the owner's yes. The switch is `WORLD = "on"` in `[vars]` of `wrangler.toml`. Without it the
server asks and answers as before, also when the tables below are not there. This is how it was done.
Try the live lists only with players of your own, and delete them afterwards with `/v1/delete`. A test page on this computer
that was built with the live address becomes a player too as soon as it has a country: delete it in its settings. The order for the live database, from this folder. Every step is safe while the old code
runs, and nothing that players have is changed:

1. The new tables:

       npx wrangler d1 execute rimal-lists --remote --command "CREATE TABLE IF NOT EXISTS boards (name TEXT PRIMARY KEY, at INTEGER NOT NULL DEFAULT 0, wait INTEGER NOT NULL DEFAULT 0, week INTEGER NOT NULL DEFAULT 0, body TEXT NOT NULL) WITHOUT ROWID; CREATE TABLE IF NOT EXISTS matches (week INTEGER NOT NULL, land TEXT NOT NULL, foe TEXT NOT NULL, PRIMARY KEY (week, land)) WITHOUT ROWID; CREATE TABLE IF NOT EXISTS reports (who TEXT NOT NULL, reporter TEXT NOT NULL, name TEXT NOT NULL, day INTEGER NOT NULL, PRIMARY KEY (who, reporter)) WITHOUT ROWID;"

2. The new columns. A second time it only says "duplicate column name":

       npx wrangler d1 execute rimal-lists --remote --command "ALTER TABLE players ADD COLUMN landed INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN top INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN lim INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN limday INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN week INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN base INTEGER NOT NULL DEFAULT 0; ALTER TABLE players ADD COLUMN hide INTEGER NOT NULL DEFAULT 0;"

3. `land` on its own and last. The server takes this column as the sign that everything else is there:

       npx wrangler d1 execute rimal-lists --remote --command "ALTER TABLE players ADD COLUMN land TEXT NOT NULL DEFAULT ''"

4. Look: `npx wrangler d1 execute rimal-lists --remote --command "PRAGMA table_info(players)"` shows 19 columns: `face`, those of step 2, and `land`.
5. Take the `#` away before `WORLD = "on"`, run the tests, `npx wrangler deploy`. Back again: put the `#` there and deploy.
   What was stored stays, and deleting an account still takes it away.

### Reported names

Three different players have to report the same name. Then everybody else sees "Player" until the owner has looked, also
when the name is changed meanwhile. A player costs nothing to make, so a report counts only from somebody who has been
here for three days and has ten stars, and five a day from each. The phone of the reporter hides the name in any case, and
nobody is told whether he counted.

    node server/names.js              who is hidden, who reported him, since when they play and with how many stars
    node server/names.js fine ID      the name is fine: it is seen again, and no report hides it any more until he changes it
    node server/names.js away ID      the name is bad: he still sees it, others do not. Another name is judged anew

Look at the reporters before a name goes: three who came on the same day are perhaps one. The lists show the decision
with their next count, usually within ten minutes. The weekly copy (below) opens a window when somebody waits.

## The weekly copy

It holds the names and the progress of players, so it lies in `~/Rimal2-Backups` on the Mac, a folder only the owner's user can
open, and never in the repo. Eight copies stay.

    node server/backup.mjs install                          runs every day at 13:00 and makes a copy once a week
    node server/backup.mjs now                              a copy at once
    node server/backup.mjs check                            is the newest one good, and what is in it?
    node server/backup.mjs restore FILE build/back.db       a database out of a copy
    node server/dev.js 8787 build/back.db on                and the real server with it, on this computer

Every copy is loaded into a database before it counts. When one does not work, or names wait for the owner, a window opens on
the Mac and stays. Without internet it tries again the next day, and says so after nine days. The daily run uses its own copy of
`backup.mjs` in `~/Library/Application Support/Rimal2-Backup` (with a `log.txt`): after a change here, `install` again. While
Cloudflare writes a copy, players wait for a moment.

When the live database is really lost: first `npx wrangler d1 time-travel info rimal-lists` (any minute of the last 7 days).
Older than that: `gunzip` a copy and `npx wrangler d1 execute NEW --remote --file copy.sql` into a new, empty database, then its id into
`wrangler.toml`. Both only with the owner's yes.

## From nothing (how it was made)

The game has a Cloudflare account of its own: the free daily limits belong to a whole account, and the owner's
other projects must not stop when many people play.

1. The owner makes the free account and signs in. No card is needed.
2. Cloudflare's tool keeps one sign-in for the whole computer, and other projects use it. Give this one a place of
   its own, in every terminal, before anything else:
   `export XDG_CONFIG_HOME=~/.config/rimal-cloudflare`
3. In this folder: `npx wrangler login` (he allows it himself), `npx wrangler whoami` (is it the right
   account?), `npx wrangler d1 create rimal-lists`, and put the printed id into `wrangler.toml`.
4. `npx wrangler d1 execute rimal-lists --remote --file schema.sql`, then `npx wrangler deploy`.
5. Build the game with `--dart-define=API=https://…`. Without it the lists are hidden.

Before a deploy, `npx wrangler dev --local` runs the server on Cloudflare's own engine on this computer. It is
stricter than Node: it takes only functions from `worker.js`.

## What it asks and answers

Every request but the first carries `Authorization: Bearer <id>.<key>`. The game makes both itself; the server
keeps only the SHA-256 of the key.

| | |
|---|---|
| `GET /v1/groups/CODE` | name, owner and size of a group, before joining |
| `POST /v1/sync` | his name and look, new points and metres; answers with all his lists. With `WORLD` on also `me.land` (his country, two small letters, or `''`), and the answer holds `world` |
| `GET /v1/world?land=bh` | the same `world` for somebody without a country, without `Authorization`; `at` is 0 and `next` is null. A phone may keep it for a minute. With `WORLD` off: `world: null` |
| `POST /v1/report` | `who` (an id) and `why: 'name'`; answers `ok: true`. Only with `WORLD` on |
| `POST /v1/groups` | a new group |
| `POST /v1/groups/CODE/join`, `/leave`, `/remove` | the owner may take somebody out |
| `GET /v1/run?player=…&day=…` | the run of a friend, to walk beside him |
| `POST /v1/login` | `kind` (`a` Apple, `g` Google), `token`, `nonce`: who he is, and his save. A phone that signs in with a known login keeps its own secret (table `phones`) |
| `GET /v1/save?rev=N` | only the number when the phone is up to date, otherwise the save too |
| `POST /v1/save` | `rev` (the last one this phone saw) and `save`. When another phone was faster nothing is written: `other: true` and the newer save come back |
| `POST /v1/logout` | the secret of this phone opens nothing any more; with `others: true` that of all his other phones. Only for who signed in, otherwise `login` |
| `POST /v1/delete` | forgets everything about him, the login and the save too; with `apple` (a fresh code) Apple hears of it |

What `world` holds:

| | |
|---|---|
| `land`, `stars` | the country and the stars that the server counts for him, `''` and 0 without a country |
| `mine`, `all` | his country and the world: `at` (his place), `count`, `next` (`name` and `need`), `top` (the first ten). `mine` is null without a country |
| `lands` | the countries with 20 players or more: `land`, `stars` (average of the best 20), `count` |
| `few` | `count` and `need` while his country is too small, otherwise null |
| `match` | `a` (his country), `b`, `x`, `y` (average new stars of the best 20 of this week), `days`, `best` (three rows for each side, their `stars` are the new ones, at first 0). Null without a match |

Every answer that brings the groups brings `world` too, because the app reads them all the same way.

## Limits

- In a minute: 40 questions from a phone, 300 from an address, 20 new players from an address (`limits.js`). More hear 429 `busy`
  with `Retry-After: 60`. New players are counted exactly (the table `doors`), the other two for
  each running copy of the server, about twelve of them on 26 December 2026. `node server/dev.js 8787 limits` counts too.
- A secret that is not known (any more) gets 401 `login`: the game then signs itself out.
- 30 people in a group, 5 groups a player, 3 better runs a day. A save has at most 12,000 letters.
- Free plan: 100,000 requests and 5 million rows read a day, 10 ms for one request. Then it answers with
  errors until midnight UTC, and never sends a bill. One request for a full group takes about 0.5 ms on an M1
  (with SQLite) and four questions to the database.
- Stars for strangers: at most what the game has (`mostStars`), and 90 new ones a day (`A_DAY` in `world.js`). When the game
  gets more levels, `LEVELS` there has to grow; a test compares it with `lib/core/levels.dart`.
- The lists of countries and world hold for ten minutes, and longer with many players, so that counting never reads more than
  2 million rows a day (`READS`). The numbers are in `docs/online.md`.
- Points come from the phone and are not checked: replaying a run takes about 140 ms, too long for the free
  plan. Among friends that is fine. Before a list for strangers the server must replay the best runs.
