# Worlds 4 to 6, new heroes and weapons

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
| 4 Empty Quarter Night | viper, dhabb, owl, jerboa, raider, camel rider | viper | King of the Dhabbs | meteorite iron | Night Walker |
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
| The Hunter | 3,500 gold | his Saluki holds the closest enemy every 8 seconds |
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
