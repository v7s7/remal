# Up to four friends in one room (31 December 2026)

The owner after his first live duel: "very fun, but a little delay". He wants 3 and 4 at the same time, 2 against 2 with teams they choose
themselves, a bigger lobby, "the powers that are here should be there too" for partners, and a shuffle for the power cards. Discussed with
ChatGPT and Gemini (both twice). This page is the plan; what is built stands under "Where it stands".

## What is played

| Mode | Players | Who wins |
|---|---|---|
| Together («فريق واحد») | 2 | how far they come, as before |
| Everybody for himself («كل واحد لنفسه») | 2, 3 or 4 | most points |
| 2 against 2 («2 ضد 2») | 4 | the points of both partners together |

- Each keeps **his own road**. A shared one would give every enemy to the faster phone.
- **Attacks go in turn** to the opponents, never twice in a row to the same (3 or 4 players). Not to the leader: then three friends beat up one.
- Whoever is reached gives 150 points: to the one who sent the enemy, and for an ordinary enemy to all opponents in equal parts (150, 75 or 50 each).
  A headshot sends an enemy back to the one who sent him.
- **All choose their powers at the same moment** (at the start and at fixed times, `clashPicks`), at most 6 seconds, and the game stands still for
  everybody. So nobody falls behind, everybody has the same number of powers, and the last 30 seconds come for all together. Before, the powers
  came with experience, each phone stopped alone, and the two drifted apart.
- **2 against 2, partners share everything:** both see the same three cards, and a card that one takes works for both. His picture stands on the
  card he took, so the other one takes another, or the same one for two steps at once. The big strike of one falls on both roads: his pale figure
  does it on the road of the friend («فزعة»). The enemies are tougher for it, for both teams alike.
- **Shuffle («اخلط»):** three other cards, never one of the three he just saw. Once in a run, for everybody, free, never for sale. On the Endless Road
  one more with every new world. Not in a duel by link: the links have no place for it, and the trainers never had one.
- One tap plays again in the same room and teams. Small stars over the names count the wins.

Thrown out: aiming at a friend of one's choice (grudges, and the thumb aims already), attacks on the leader, a secret help for whoever is behind
(friends notice it), sharing shuffles (quarrel), half strength for the partner's card (nobody understands it).

## The delay

A word needs about 130 ms from phone to phone: the rooms are in Europe, the closest place Cloudflare has for them. But the other one was seen half a
second late, because words went out only every 0.2 s and his figure walked another 0.25 s behind. Now every shot, card and strike goes out at once,
and the figure follows as closely as the line allows.

## How it is built

- `Sim` with `clash`: `rivals` (seats in the order in which attacks go), `sends` (kind, to), `comes` (step, kind, from), `gave` (points for each seat),
  `gifts` (step, power: what the partner took), `aids` (step, hero, aim: the partner's strike). `comes`, `gifts` and `aids` are decided by the phone
  of the one they come to, and go over the line with his aims: so every phone replays the same run, whenever a word arrived.
- `LiveDuel` holds one run for each of the others (`Rival`).
- A shuffle is a pick with the number `shuffled` (after the last power).
- The server (`server/rooms/room.js`) knows rooms of up to four. It writes the seat of the sender (`f`) into every word. Phones with older versions keep
  their rooms of two and are told that they have to update when they meet a new one.

## Where it stands

Built on 31 December 2026: rules, room server, lobby, run, result, shuffle. **Online since 31 December 2026:** the room server, build 22 in TestFlight (team) and the web page; build 23 took its place on 1 January 2027. Google Play and the public link of
TestFlight still have build 21, which cannot meet 22 or 23 in a room. Phones with build 21 go on playing with each other on the new server.

Measured with computer players (`tool/versus.dart`):

- Every phone counts the same points for everybody: 2, 3 and 4 players and all ways to make two teams, on slow lines and after a cut.
- Equal players win about equally often. A sharp one wins 68% against a middle one and 90% against a clumsy one (1 against 1, 60 games).
- Every hero is worth about the same: with equal players the other six win 39 to 58% against the archer, 49% on average (72 games each). Before, it was 62%, also in
  the version online: his rain was the weakest strike in a live duel. So there it does a third more (`clashRain`). Slowing the enemies instead did not help.
- Nobody on the screen: 2 to 4% of the time.
- How many enemies are sent depends on the weapon and the world the game chose, the same for all: about 20 on average, 5 to 10 with a heavy gun, up to 50 with the
  quick bow in the desert or the mountains.
- What the shuffle is worth to somebody who always takes the best card: 2 to 3 more levels won out of 100, and nothing worth naming on the Endless
  Road (`tool/balance.dart shuffle`). So nothing had to be made harder for it.

Played on 31 December 2026 with real pages of the web build against the room server on this Mac, over a line of 60 ms each way: four pages two against two and three pages each
for himself. They met in one room, began by themselves within 10 seconds, and all of them told the same points at the end.

Not tried yet: four real phones on four networks.

## After the first evenings (1 January 2027)

The owner played with his brother. What he said, and what came of it (online since 1 January 2027: build 23 in TestFlight for the team, and the web page):

| What he said | The cause | Now |
|---|---|---|
| "I think his shots are mine, so I aim too low" | both had the same arrows and white dots | the friend is teal and pale, his own is golden, larger and in front |
| "There was slow motion, is it lag?" | not the line: a phone with few pictures a second slowed down both (18 pictures: 90%, slowest second 58% with 12). And the calm eye of the Tracker slows the enemies for both without a word | always 100%, slowest second 96%, also with 12 pictures a second. The eye says whose it was |
| "Adding a friend should be easier, a button in the lobby" | only a link did it | a button at his feet, and he says yes |
| "How is the weapon chosen against each other?" | the game chose one of eight, the same for all, and said it nowhere | they see it in the room and may choose |
| "Can it be longer than a minute and a half?" | | 2 minutes, or 1:30, or 3:00 |

Thrown out: a button for friends in the lists of the leaders (strangers could ask everybody), each his own weapon in a duel (whoever has the better one wins), an arrow of another shape for the friend
(a different colour is seen sooner).

Measured with games of 2 minutes: every hero wins 42 to 63% against the archer (72 games each). Every phone counts the same points in 2 and in 3 minutes, with two, three and four players.
