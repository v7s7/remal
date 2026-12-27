# Worlds 4 to 7, new heroes and weapons

Decided on 25 December 2026: the owner asked for new weapons, heroes, maps and enemies, with ideas
from other games. The worlds are places of Arabia that the game did not have yet: the desert at
night, the green monsoon of Dhofar, and the black lava fields.

## What we took from other games

- One new enemy at a time, alone first (Plants vs. Zombies, Kingdom Rush). Each new enemy asks for something else, not only
  for more hits: when to shoot, where to aim, whom to shoot first.
- Known kinds of enemies in tower games that the game did not have: one that digs, one that falls in two,
  a rider who gets off, one that makes the others faster.
- Every trick is shown before it hurts: dust, a "!", a swinging sling, a ball of quills. Nothing is left
  to chance.
- A weapon changes how a fight goes, not only its numbers (the bouncing arrow of
  Archero): jumps on, slows, two quick shots, pushes away.

## The worlds

| World | Enemies, in the order they come | Giant (5) | Boss (10) | Material | Gear |
|---|---|---|---|---|---|
| 4 Empty Quarter Nights | viper, dhabb, owl, jerboa, raider, camel rider | viper | King of the Dhabbs | meteorite iron | Night Walker |
| 5 The Rains of Dhofar | mongoose, slinger, stork, caracal, flag bearer, bull | bull | King of the Leopards | frankincense | Incense Trader |
| 6 The Black Harrat | beetle, porcupine, eagle, basalt man, smith, oryx | basalt man | Volcano Giant | obsidian | Master Smith |

Thirty more levels (31 to 60), 42 to 60 seconds each. The same three stars, prizes, gear and hard mode as
in the first worlds.

## Tricks (`Trick` in `balance.dart`, `_trick` in `sim.dart`)

- **Dig** (dhabb and its king): goes under the sand, nothing hits it there, and a small mound shows where it
  is. Closer than `digNear` it stays on the sand.
- **Swoop** (owl): waits high up, "!", then dives. The stork swings up and down on its way, and the eagle has
  a shield on its body: aim at the head.
- **Sling** (slinger): stands and throws a stone. One hit breaks the stone. It makes dizzy for half a second.
- **Flag** (bearer): everybody else walks 35% faster while he is there.
- **Roll** (porcupine): a ball of quills, a shot does a fifth, also in the head. It opens again.
- **Leap** (King of the Leopards): "!", then far ahead. A headshot in time stops him.
- **Falls in two** (`leaves`): a rider gets off his fallen camel, a basalt man breaks into two small ones.
  They bring nothing new in the book: they stand on the page of the big one.
- The Volcano Giant throws one boulder and a stone after it, two when he is angry.

## Heroes and weapons

| | How he gets it | What it does |
|---|---|---|
| The Hunter | 3,500 gold | his Saluki walks beside him and holds the closest enemy every 6 seconds |
| The Tracker | beat world 5 | his first hit on every enemy is 1.8 times as strong |
| Meteorite bow | beat world 4 | an arrow jumps on to two more enemies, 70% each time |
| Frankincense bow | 5,000 gold | resin: whoever it hits goes at half speed for 1.8 seconds |
| Double barrel | 4,000 gold | two shots, one right after the other |
| Thunder gun | beat world 6 | pushes back, and goes through two |

## Kept as it was

- Duels and the friends' road of the day stay in the first three worlds with the first eight weapons
  (`duelWorlds`, `duelArms`): old links and the numbers of the ten trainers stay good, and an older app
  understands them. `duelRules` did not change.
- The Daily Challenge gets six new kinds of day on 27 December 2026 (`Daily.laterFrom`). The days before keep
  their road, so nobody's challenge changed in the middle of it.
- The Endless Road goes through all six worlds. The round (stronger mix) still changes every three worlds
  (`roundLaps`), so old records are still fair: the bots come about as far as before, within 10%.
- Whoever had won all thirty levels goes on in world 4.

## Numbers (25 December 2026, `tool/balance.dart`)

- All sixty levels: 107 minutes of pure playing for a sharp player, 192 for a clumsy one.
- The last boss takes 5 tries (sharp) to 14 (clumsy).
- Hard mode of worlds 4 to 6: a sharp player needs 1 to 7 tries for a level.

## Pictures

- Paintings were made with ChatGPT on a green screen: `art/raw/night`, `art/raw/dhofar`, `art/raw/harrat`, the
  sheets in `art/raw/foes`, `art/raw/gear` and `art/raw/heroes`.
- The double barrel and the thunder gun are put together from our own paintings by `tool/art/guns.js`.
- In the walking pictures of the Hunter and the Tracker one hand rests on the belt. Their legs are cut from
  the picture with the gun, or they would have three hands.
- A place chosen on purpose not to use: AlUla and Mada'in Salih, out of respect.

# World 7: The Arab Future (المستقبل العربي)

Decided on 25 December 2026: the owner asked for a world that is "a little future, and Arab".

## The look

What is old and Arab, thought one step further. Nothing in it could stand in just any science fiction game.

- Wind towers (barjeel) cool the city as they always did, houses have mashrabiya windows and domes.
- A train runs on an old stone aqueduct, and water flows through the sand like a falaj.
- Dhows fly, a palm has leaves that drink the sun, a fountain is an eight-point star.
- The machines have gears and joints of bronze, as in Al-Jazari's Book of Ingenious Devices (1206), Sadu
  cloth on their backs and leather masks. Their light is sky blue, and so are the bands in the sand.
- The day goes from a gold morning to a violet evening, when small lamps light up over the road.

## The machines

Six kinds, one at a time, then a giant and a boss. Each asks for something else.

| Level | Enemy | What it does | What helps |
|---|---|---|---|
| 1 | Machine Fennec | small, quick, never alone | |
| 2 | Fixer (`mend`) | stands and mends whoever is hurt most, a quarter of its health; after eight times his lamp is empty | a headshot stops him |
| 3 | Flying Lantern (`carry`) | sets a fennec down in front of him | beaten before, both are gone |
| 4 | Mirage Gazelle (`mirage`) | two images of light run with it | the real one has a shadow |
| 5 | Giant Machine Falcon (`swoop`) | dives, then climbs again: the first giant that flies | |
| 6 | Shield Guard (`refill`) | his shield fills up after 2.6 seconds without a hit | the head |
| 8 | Machine Camel (`leaves`) | two fennecs jump out of its boxes | |
| 10 | Machine Lion (`mane`) | shuts its mane like a shield, opens it and throws two balls of light, three when angry | wait until it opens, shoot the balls down |

## What else is new

- The Light bow, for beating the lion: every fifth arrow is one of light, 2.5 times as strong, and goes through all.
- The Inventor's set (six pieces) and its material, sun glass.
- No new hero this time.
- The Daily Challenge gets two kinds of day in this world on 3 January 2027 (`Daily.futureFrom`). Days before keep
  their road. Duels and the friends' road stay as they were.
- The Endless Road goes through all seven worlds.

## Numbers (25 December 2026, `tool/balance.dart`)

- The ten levels take a sharp player about 19 tries and a clumsy one about 45: about as many as the Black Harrat.
- All seventy levels: 125 minutes of pure playing for a sharp player, 234 for a clumsy one.
- The lion takes 3 tries (sharp) to 6 (clumsy). On hard no level takes a sharp player more than 6.

## Pictures

- The background and the sheet of houses and palms were made with Gemini, the machines, the two men, the lion, the
  gear and the bow with ChatGPT: `art/raw/future`, `art/raw/foes` (`machines`, `men3`, `lion`), `art/raw/gear/inventor.webp`.
- The lion is two pictures on one canvas, open and shut. Only the mane differs, so one can turn into the other.
- Rotors, shield, lamp, beam and balls of light are drawn in code (`lib/game/machines.dart`).
