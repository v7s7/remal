# Sounds

Short sound effects only. The game has no music, by the owner's decision.

## Real recordings

17 sounds are cut and mixed by `tool/sfx/real.js` from two packs by Kenney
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
| `bow_quiver` | handleSmallLeather |
| `upgrade_weapon` | impactMetal_heavy, drawKnife3 |
| `upgrade_rate` | knifeSlice, knifeSlice2 |

## Made in code

No recording in these packs fits the other 13 sounds, so `tool/sfx/make.js`
still makes them: `bow_release1` to `3`, `bow_draw`, `musket_shot1` and `2`,
`levelup`, `win`, `gameover`, `boss`, `explosion`, `whoosh` and `grit`. A real bow
and a real musket shot are still wanted.
