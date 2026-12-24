# Rimal 2 / رمال 2

A Flutter + Flame phone game: an archer walks through the desert, the player slides a finger
to aim. Arabic is the main language, so check right-to-left layout and letter joining in every
picture you render.

## Two computers

The project is used on a Windows PC and a Mac through this GitHub repo.

- Run `git pull` before starting work.
- Use relative paths and tools that run on both Windows and macOS.
- Write down decisions about style, fonts and colours here, because chats do not sync.
- Use Flutter **3.50.4** exactly. Other Flutter apps on these computers use other versions, so
  keep this one in its own folder and never upgrade a shared one.

## Files

- This repo is public. Never commit passwords, API keys, signing keys, client files or personal details.
- Put renders and exported videos in `renders/` (ignored by Git).
- GitHub rejects files over 100 MB. Ask before adding large media or setting up Git LFS.

| Folder | What it is |
|---|---|
| `lib/core` | The rules, in plain Dart: `sim.dart` (one run), `balance.dart` (every number), `profile.dart` (saved progress). No Flutter imports. |
| `lib/game` | Draws the run with Flame: scenery, creatures, effects. |
| `lib/ui` | Home, sheets, cards, pause, results. `kit.dart` holds the look. |
| `lib/app` | Words in both languages, sound, saving, app state. |
| `art/raw` | Original paintings, most on a green screen. |
| `assets` | What the game loads. `assets/images` and `lib/core/art_data.g.dart` are generated: do not edit them. |
| `tool` | Art, icon and sound builders, the balance bots, screenshots. |

## Commands

- Check: `flutter analyze` and `flutter test`. `test/app_test.dart` plays the real app.
- Pictures for checking the design: `flutter test tool/shots.dart --dart-define=SET=home`
  (or `run`, `end`, `sizes`), then look in `renders/shots`.
- Balance: `dart run tool/balance.dart 0` (or `1` for era 2).
- Rebuild art: `cd tool/art`, `npm install`, `npm run build`. App icons: `node icons.js`.
- Browser build with the test hook: `flutter build web --dart-define=HOOK=true`, then
  `node tool/serve.js 8321`. The address options are listed in `lib/app/hook.dart`. Never
  publish a build made with the hook.
- Android builds started by Claude on the Windows PC can fail with "Unable to establish loopback
  connection". Set `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<project>/build/tmp` for that
  command and create the folder first.

## Look

- Painted cartoon with a thick dark ink outline. The hero wears a white thobe, a rust-red vest,
  and a ghutra with a black agal, and his face is covered.
- The logo is `art/raw/logo.webp`, given by the owner. Never redraw, recolour or crop it.
- Panels are parchment in a leather frame with gold stitching and eight-point stars.
- Ink `#3A1D0E`, brown `#6B3A1C`, cream `#FFF4DC`, gold `#FFC94A`, loading brown `#5B2A20`.
- Buttons: red for the main action, amber for the second, teal for going back or choosing,
  green for buying, grey for off. The exact colours are in `Look` in `lib/ui/kit.dart`.
- Lalezar for headlines, numbers and buttons. Rubik for reading text. Both are under the Open
  Font License.
- Numbers always run left to right, also in Arabic ("11%", not "%11"). `S._t`, `Words` and
  `InkWords` handle it.

## Halal rules (the owner's decision)

- Modest clothing for every character. No women's figures shown in a revealing way.
- No gambling: no lucky draws, loot boxes, spinning wheels or paid chances. Players always see
  what a thing is and what it costs before they get it.
- No alcohol, no idols or worship, no magic, sorcery or fortune-telling, and nothing that
  touches the Prophets, the Companions, the Quran or acts of worship.
- No blood or gore. No music.
- If it is unclear whether something fits, ask the owner.

## Decisions

- The stage is at least 880×440 units and grows to fit the screen. An upright screen turns it 90°.
- On wide phones the extra room goes behind the hero, so enemies always appear off-screen.
- A screen that shows panels over the game uses `StackFit.expand`. Without it the game shrinks
  to the size of the panel.
- Slow phones get fewer effects, not a lower resolution.
- Scenery pictures have 8 clear pixels around them. Without them Android draws a thin frame
  around tinted pictures.
- Every screen that handles Back itself has a `PopScope`. New Android versions skip the game's
  own Back handling without it.
- Sound uses Android's game channel, so the volume keys work and the player's own music keeps
  playing.
- These numbers are ours, not from the original design: fire-rate caps 3.2 (bow) and 1.9
  (musket), knock-back ×0.2, and the enemy mix. Without upgrades a beginner bot gets 57% of the way
  in era 1 and 59% in era 2. The original design asked for 45–55% and 40–50%.
- **No music**, by the owner's decision. Short sound effects only.
- The sound effects are temporary and made by `tool/sfx/make.js`.
