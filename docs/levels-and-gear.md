# Levels, new enemies and gear: the plan

Decided on 24 December 2026, after the owner finished the whole game in a few minutes and asked for
a harder game, levels ("first no flying, then flying, then jumping") and a nice inventory.
Before this, a new player won all three worlds in about 5 runs and 7 minutes
(`dart run tool/balance.dart whole`).

## What similar games taught us

- Players of Shoot Die Repeat complain about too few levels, ads, sudden walls, and upgrades that
  change nothing because the enemies grow with them.
- Kingdom Rush brings one new enemy at a time: alone first, then mixed, then an easier level.
- Players like finding and improving gear. They hate random boxes, too many currencies, and red
  marks on every button.
- Endless modes stay interesting when each round is visibly harder and has its own rule.

## Levels

- 3 worlds with 10 levels each, 30 to 60 seconds a level. Level 5 has a giant of a known animal or
  man, level 10 the boss of the world. A level without a boss is won when the road is walked and the
  last enemy is beaten.
- A new enemy comes alone in the first part of its level, then mixed with the others.
- Three stars: win; a number of headshots; nobody came closer than a shown distance.
- Every first win pays gold and the material of that world. Six levels in each world bring a piece of
  gear. What a level gives is shown before he plays.
- Winning level 10 opens the next world, as beating the boss did before.

| World | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| Desert | scorpion | + hyena | pack | + kite (flies) | giant ibex (charges) | + locust (jumps) | mixed | + ibex | all | golem |
| Coast | corsair | + marine | + crow (flies) | + crab (jumps) | giant brute | + shields | mixed | + brute | all | captain |
| Mountain | jackal | + wolf | + vulture (flies) | + baboon (jumps) | giant bear | shields and packs | mixed | + bear | all | chief |

## New behaviours

- **Jumping** (locust, crab, baboon): crouches, then leaps high and far. Shoot it in the air.
- **Charging** (ibex, bear): stops, shows a "!" for a moment, then runs.
- **Curving flight:** flyers swing up and down on their way.
- **Shield** (men of the coast and the mountains): body hits hit the shield until it breaks,
  headshots go past it.
- **Strong ones** on the Endless Road from the second round: more health, more gold, a red shine.

## Gear

- Six places around the hero, next to his weapon: quiver (damage), arm guard (fire rate), spyglass
  (headshots), vest (protects from boulders, later one more Second Wind), boots (levels up faster),
  water skin (gold).
- Three sets: Traveller (desert), Pearl Diver (coast), Mountain Guard (mountains). 18 pieces.
  Two, four and six pieces of one set give a bonus.
- Ten steps for each piece, paid with gold and one material per world: leather, pearls, iron.
  The frame changes its colour with the steps: white, green, blue, purple, gold.
- **No chance anywhere.** Each piece comes from one known level. No boxes, no merging of doubles,
  no charms or amulets. The screen says where to get what is missing.

## Endless Road

- Every world is harder than the one before it (`roadHp`, `lapSpeed`, `lapGap` in `balance.dart`).
- Each round has a name with its number, so it is clear that "Desert, round 2" is not the first one.
