# The server of the friends' lists

Plain JavaScript, nothing to install. The rules are in `docs/online.md`.

| File | What it is |
|---|---|
| `worker.js` | Everything: groups, the list of the week and of the month, medals. |
| `schema.sql` | The tables. |
| `d1.js`, `dev.js` | The same server on this computer, with the SQLite of Node (24 or newer). |
| `worker.test.js` | Its tests. |

## On this computer

    node --test server/worker.test.js
    node server/dev.js 8787
    dart run tool/friends.dart            four computer friends, prints #g=CODE
    flutter build web --dart-define=HOOK=true --dart-define=API=http://localhost:8787
    node tool/serve.js 8321

Then open `http://localhost:8321/?lang=ar&fresh=1&tutorial=0#g=CODE`.

## Going online (only after the owner says yes)

1. The owner makes a free Cloudflare account. No card is needed.
2. In this folder: `npx wrangler login` (he signs in himself), `npx wrangler d1 create rimal-lists`, and put
   the printed id into `wrangler.toml`.
3. `npx wrangler d1 execute rimal-lists --remote --file schema.sql`, then `npx wrangler deploy`.
4. Build the game with `--dart-define=API=https://…`. Without it the lists are hidden.

## What it asks and answers

Every request but the first carries `Authorization: Bearer <id>.<key>`. The game makes both itself; the server
keeps only the SHA-256 of the key.

| | |
|---|---|
| `GET /v1/groups/CODE` | name, owner and size of a group, before joining |
| `POST /v1/sync` | his name and look, new points and metres; answers with all his lists |
| `POST /v1/groups` | a new group |
| `POST /v1/groups/CODE/join`, `/leave`, `/remove` | the owner may take somebody out |
| `GET /v1/run?player=…&day=…` | the run of a friend, to walk beside him |
| `POST /v1/delete` | forgets everything about him |

## Limits

- 30 people in a group, 5 groups a player, 3 better runs a day.
- Free plan: 100,000 requests and 5 million rows read a day, 10 ms for one request. Then it answers with
  errors until midnight UTC, and never sends a bill. One request for a full group takes about 0.5 ms on an M1
  (with SQLite) and four questions to the database.
- Points come from the phone and are not checked: replaying a run takes about 140 ms, too long for the free
  plan. Among friends that is fine. Before a list for strangers the server must replay the best runs.
