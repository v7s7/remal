# Sounds

Short sound effects only. The game has no music, by the owner's decision.

## Real recordings

24 sounds are cut and mixed by `tool/sfx/real.js` from two packs by Kenney
(www.kenney.nl), both under Creative Commons Zero (CC0):

- RPG Audio, https://kenney.nl/assets/rpg-audio
- Impact Sounds, https://kenney.nl/assets/impact-sounds

They were downloaded on 25 December 2026. The recordings that are used and both
licence texts are in `tool/sfx/kenney`.

| Sound | Recordings |
|---|---|
| `coin` | handleCoins2 |
| `coins` | handleCoins |
| `upgrade_income` | handleCoins, handleCoins2 |
| `clang` | impactMetal_medium |
| `crack` | impactPlank_medium, impactMetal_heavy, impactWood_light, impactWood_medium |
| `land` | impactSoft_heavy, footstep_snow |
| `rock` | impactMining, footstep_concrete |
| `knock` | impactWood_medium |
| `tap` | impactWood_light |
| `pick` | bookFlip3, impactWood_light |
| `mission` | bookFlip2, bookClose |
| `pump_back` | metalClick |
| `pump_fwd` | metalLatch |
| `bow_nock` | impactWood_light |
| `bow_draw` | handleSmallLeather |
| `hit` | impactSoft_heavy, impactWood_light |
| `head1` to `head3` | impactWood_light, impactSoft_heavy, impactPlank_medium, impactMining, impactMetal_medium, impactMetal_heavy |
| `combo` | drawKnife3, impactMetal_heavy, impactPlank_medium |
| `star1` to `star3` | impactPlank_medium, impactMetal_medium, impactMetal_heavy, impactSoft_heavy, handleCoins, handleCoins2 |
| `bow_quiver` | handleSmallLeather |
| `upgrade_weapon` | impactMetal_heavy, drawKnife3 |
| `upgrade_rate` | knifeSlice, knifeSlice2 |

The bow, the gun and the animals come from free recordings (the bow with a little wood and
air from Kenney's packs), downloaded on 26
December 2026 with the owner's yes. Copies are in `tool/sfx/free`:

| Sound | Recording | Licence |
|---|---|---|
| `bow_release1` to `3` | "Archery" by Joseph Sardin, https://bigsoundbank.com/detail-0549-archery.html | CC0 |
| `musket_shot1`, `2` | "Rifle: Shot #1" by Joseph Sardin, https://bigsoundbank.com/rifle-shot-1-s2853.html | CC0 |
| `dog1`, `2` | "Old dog barking #1" by Joseph Sardin, https://bigsoundbank.com/old-dog-barking-1-s2352.html | CC0 |
| `falcon1`, `2` | "Raven and Peregrine", Bryce Canyon National Park, U.S. National Park Service, https://www.nps.gov/subjects/sound/sounds-peregrine-raven_bryce.htm | work of the U.S. government, public domain |

## Made in code

No recording fits the other 7 sounds yet, so `tool/sfx/make.js` still makes them:
`levelup`, `win`, `gameover`, `boss`, `explosion`, `whoosh` and `grit`.
