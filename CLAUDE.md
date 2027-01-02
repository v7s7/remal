# Rimal / رمال

A Flutter + Flame phone game: an archer walks through the desert, the player slides a finger
to aim. Arabic is the main language, so check right-to-left layout and letter joining in every
picture you render.

The game was called "Rimal 2" until 27 December 2026. Now it is **Rimal / رمال** everywhere a person can read it (the owner's decision). The old name
stays only where a change would break something: the app ID `com.rimal.rimal2`, the key of the saved progress (`rimal2` in `store.dart` and
`web/index.html`), the addresses of the servers (`rimal2.workers.dev`), the mail group, the Google Cloud project, Apple's profile, and the
folders of the backup. Never "tidy up" one of those.

## Two computers

The project is used on a Windows PC and a Mac through this GitHub repo.

- Run `git pull` before starting work.
- Use relative paths and tools that run on both Windows and macOS.
- Write down decisions about style, fonts and colours here, because chats do not sync.
- Use Flutter **3.50.4** exactly. Other Flutter apps on these computers use other versions, so
  keep this one in its own folder and never upgrade a shared one.
- On the Mac it is in `~/Developer/flutter-3.50.4/flutter`. Use its `bin/flutter` and `bin/dart`
  for every command in this file. Plain `flutter` there is an older version that cannot run the
  game.

## Files

- This repo is public. Never commit passwords, API keys, signing keys, client files or personal details.
- Put renders and exported videos in `renders/` (ignored by Git).
- GitHub rejects files over 100 MB. Ask before adding large media or setting up Git LFS.
- Since 30 December 2026 the CEO leads the project (the owner: "I want my bro to handle it now, he is the CEO"). `docs/handover.md` is his page: where everything
  stands, which accounts and keys there are, what waits for a decision. Keep it true: change it with every build that goes out and every decision.
  Everything about the game belongs in this repo, except secrets and players' data.
- `docs/master-prompt.md` is the whole game in one prompt, for any AI (the owner asked for it on 27 December 2026). When a number in it changes or a
  big new part comes, change it there too. Nothing private goes into it.

| Folder | What it is |
|---|---|
| `lib/core` | The rules, in plain Dart: `sim.dart` (one run), `action.dart` (what he does himself besides aiming), `balance.dart` (every number), `levels.dart` (the 70 levels), `gear.dart` (what he wears), `book.dart` (enemy book, star prizes), `faces.dart` (the pictures for the profile), `profile.dart` (saved progress), `daily.dart` (Daily Challenge), `duel.dart` (1 against 1 in a link), `team.dart` (two friends on one road, live), `versus.dart` (two to four friends against each other, or two against two, live), `ladder.dart` (the friends' lists of the week and the month), `lands.dart` (the countries and their names), `exact.dart` (sine and powers that are the same everywhere), `bot.dart` (test players). No Flutter imports. |
| `lib/game` | Draws the run with Flame: `run_game` (the run), `action` (draws the big strikes, the jar, the thief), `clash` (what a live duel shows), `hero`, `scenery`, `air` (light and weather), `effects`, `flex` (bends a picture), `spring`, `throw` (what his hands do for a big strike), `outline` (where an enemy is really painted), `golem` (the first boss, a puppet), `hound` (the hunter's dog), `creature` (an enemy as a net of triangles), `rig` (his legs and his walk), `fall` (how he falls), `legs.g.dart` (measured, see `tool/walk.dart`), `steps` (the steps and footprints of the hero), `slinger` (his sling), `machines` (the light of the machines in world 7). |
| `lib/ui` | Home, level map, bag (`collection` with `gear_tab`, `book_tab` and `training`), `shop` (weapons, heroes, outfits, pictures), `leaders` (friends, country, world, countries, the match) with `land_page`, `profile_page` (his and that of others), `faces` (buying and choosing a picture), `keep_page` (login), `settings`, sheets, cards, pause, results, `strike_button` (the one button of a run), `duel` (all of a duel), `trainers` (the ten trainers on one road), `friends` (groups, the road of the day), `together_page` (the room of up to four friends, its sign on every page, the run and the result), `results` and `crest` (the page at the end of a run and its stars), `share_sheet` (the result as a picture), `admin_page` (the page of the owner). `kit.dart` holds the look and the screen transitions, `pages.dart` the parts of a full page (`GamePage`, tabs, slabs), `figures.dart` heroes and weapons as pictures, `numbers.dart` the numbers of upgrades and gear and the two lines of a weapon. |
| `lib/app` | Words in both languages, sound, saving, app state, `share.dart` (sending a result, and the link in it), `online.dart` (talks to the server of the lists), `together.dart` (the room where two friends meet), `live.dart` (what the owner sets for everybody while they play), `cloud.dart` and `sign_in.dart` (login and saved progress). |
| `art/raw` | Original paintings, most on a green screen. |
| `assets` | What the game loads. `assets/images` and `lib/core/art_data.g.dart` are generated: do not edit them. |
| `server` | The server of the lists (Cloudflare Worker, D1), online for the page for testers: friends, and countries and world (`world.js`). `live.js`: the owner's page. `server/rooms`: a Worker of its own for the rooms of up to four friends, online. See its README. |
| `tool` | Art, icon and sound builders, the balance bots, screenshots, the page for testers. `release`: sending a build to TestFlight. |

## Commands

- Check: `flutter analyze` and `flutter test`. `test/app_test.dart` plays the real app. Two `flutter test`
  runs must not start in the same second: they fight over one built file and one of them stops.
- Pictures for checking the design: `flutter test tool/shots.dart --dart-define=SET=home`
  (or `levels`, `run`, `later`, `tricks`, `worlds`, `road`, `daily`, `end`, `sizes`, `heroes`, `motion`, `jumps`, `first`, `golem`, `back`, `door`, `cards`, `duel`, `team`, `trainers`, `pause`, `notes`, `friends`, `login`, `pages`, `quick`, `train`, `return`), then look in `renders/shots`.
  `later` plays the runs of worlds 4 to 7 and the Endless Road through all worlds, `tricks` films every new enemy,
  `worlds` shows the map, bag and book of a player who has come that far.
  `book` shows the whole enemy book and the pictures in the shop.
  `pages` shows every full page; `--dart-define=ONLY=ar` (or `en`, `tab`, `up` for an upright phone) takes one part of it.
  `train` shows the dog on Home and in the bag, and the window where he trains it, the net and the falcon.
  `apart` shows gear, the window that takes it apart, and the weights in the enemy book.
  `quick` shows Home on six kinds of screens: a new player without gold, and one with everything high and a run he left halfway.
  `door` shows the star door half open and the three power cards. `cards` shows the cards for the falcon, the dog and the net, pairs of
  powers, and what they do.
  `return` shows the caravan, the chest of the day and the win streak on five screens.
  `back` shows what calls a player back: the flags, the headshots in a row, the road marks, the week's prize, the sign on today's challenge and the star prize on a result.
  `first` shows the first minutes, the numbers and the share card. `golem` shows the first boss walking, lifting and throwing.
  `motion` saves 24 pictures, 1/30 s apart, around a bow shot and a gun shot.
- Movement: `flutter test tool/walk.dart --dart-define=SET=walk` (or `fall`, `slope`, `bones`, `parts`; `ONLY=oryx,rider`, `BIG=true`) draws every
  enemy step by step into `renders/walk`. After a new painting of an enemy: put the numbers of his legs into `legsOf` in `rig.dart` (`bones` and
  `parts` show them on the picture), then run `SET=measure`, which writes `lib/game/legs.g.dart`.
  `flutter test tool/film.dart --dart-define=ERA=0` (`SET=cast|boss|play|lose|dog|throw|charge|push`, `CLOSE=true`; `push` shoots at a light, a middle, a heavy one and the boss without a pause (`ARM=11`, `RATE=400`); `throw` shows who throws stones; `charge` who runs or charges, hit in the body, in the head and by nobody (`WHO=bear`); `dog` with `TRAIN=0` to `5`, and `HERO=1` or `2` for the falcon or the net) films the real run into `renders/film` (needs ffmpeg).
- How he walks, close up, with dust and footprints: `flutter test tool/stroll.dart` (`WAY=ahead|back|turn|duel|start|startback`, `ERA=0`, `HERO=0`), then `renders/stroll`.
  The win picture of all heroes and weapons: `flutter test tool/win.dart`, then `renders/win`. A headshot step by step: `tool/head.dart`, then `renders/head`.
- The page at the end of a run, every case without playing it: `flutter test tool/ending.dart` (`ONLY=three,boss`, `LANG=en`, `SIZE=se,tab,up,fold`, `FILM=three` for a film), then `renders/ending`.
- The big strikes, the jar, the thief, a boulder that falls on its boss, a rush and the first hint: `flutter test tool/strike.dart`
  (`WHO=rain,jar`, `STEP=3`, `BACK=true`, `ARM=4`, or `FILM=true` for films with 60 pictures a second), then `renders/strike`.
- The way of a shot, large: `flutter test tool/aim.dart` (`HERO=0`, `ARMS=0,4,9`), then `renders/aim`. Weapon, white dots and shot have to lie on
  one line (the thin red one). `AIMS=-0.6,-0.8,-1.047` for other directions; `tool/strike.dart` takes `AIM=-1.0`.
- Every enemy of worlds 4 to 7 and all giants with what they do, 24 small pictures of each: `flutter test tool/foes.dart` (`WHO=smith,camel`, `PART=0/2`), then `renders/foes`.
- Pictures for the stores: `flutter test tool/store.dart` (`ONLY=iphone|ipad|play`, `LANG=ar|en`), then `renders/store`. Texts, answers and
  the list of what is open before the release: `docs/stores.md`.
- A finished Reel out of the real game (1080x1920, 60 pictures a second, with its sounds, no music): `flutter test tool/reel.dart` (two minutes;
  `SHEET=true` a quick look, `FROM=5 TO=7 PART=hit` a piece, `SOUND=true` only the sound), then `renders/reel`. The film shows only what the game
  really does; the finger, the camera, the slow moment and the words are the film's. Words, finger and logo stay above the lowest fifth, where
  Instagram writes its own.
- Several pictures on one sheet: `node tool/sheets/shotsheet.js name 3 660 home_ar home_en …`.
  `strip.js` does the same for numbered pictures, `contact.js` for `assets/images`. They need
  `npm install` in `tool/art` first.
- Balance: `dart run tool/balance.dart whole` plays the whole game with four players, from clumsy
  to sharp, and prints the tries for every level (`whole free`: players who never buy a gun). `power` shows how
  strong every weapon really is, `endless` what a run pays and a level costs far beyond the last level, `spend` whether every upgrade
  is worth its gold (`whole rate`, `whole income`, `whole weapon`: players who never buy that one). `cards twin pierce 'twin + pierce'` shows what a power is worth in each step, in times the health of the
  enemies. `shuffle` shows what the shuffle is worth. Also `road`, `daily`, `duel`, `weapons`, `heroes`, and
  `0` to `5` for a whole world in one run. Compiled it is much faster: `dart compile exe tool/balance.dart -o build/tools/balance`.
- After a change of the rules of a duel: raise `duelRules`, run `dart run tool/trainers.dart` (records the
  ten trainers again) and store the new numbers in `test/duel_test.dart`.
- The live duel: `dart run tool/versus.dart` lets computer players from clumsy to sharp play it (`all 40`; `heroes`: every hero against the archer; `four 20`: three and four for themselves; `sides 20`, `sides 20 heroes`, `sides 20 shuffle`: two against two; `phones 1`: does every phone count the same? `dart run -DLEN=180 …` for games of 3 minutes), and `flutter test tool/clash.dart`
  (`SHOW=sends,near,back,caught,his,last`, `LANG=en`, `BACK=true`, `UP=true`) films its moments into `renders/clash`.
- Two friends on one road: `dart run tool/team.dart net 20 60,120` plays two phones with a slow connection against each other and says whether both saw
  the same, `alone 40` how far two come and one, `pairs 20` how far two of different strength come. `SET=team` of the shots shows
  every screen of it, `SET=versus` the live duel and the windows of Home, `SET=four` everything with four friends (`PART=solo|sides`, `ONLY=ar,en,se,tab,up,fold`). The big strike of the friend, close up and slow: `flutter test tool/pair.dart` (`HERO=0,4`, `ARM=4`,
  `BOTH=true`, `BACK=true`, `WIDE=true`, `SIDES=true`: the partner in 2 against 2), then `renders/pair`. `SET=room` of the shots: adding a friend in the room, weapon and time, whose shots are whose. How the cards are shuffled and how the partner's power flies over: `tool/mix.dart`
  (`SHOW=mix,gift`), then `renders/mix`. With real pages and the real server: `server/README.md`, "The rooms".
- A change of `sim.dart` that should change nothing: `dart run tool/finger.dart` before and after it. It plays 52 runs of every kind and prints a number for
  each; both lists have to be the same.
- After a change of the rules `test/team_test.dart` may say that they are not those of `teamRules`: then raise it and write the new number there. Phones with other rules cannot
  meet in a room (`roomRules`): the game says that one of them has to update.
- Many phones at once: `flutter test tool/many.dart` (`SEED=2`) starts the server on this computer and lets about 180 made-up players with the real
  code of the app play twelve days on a bad connection. Every evening it compares all lists with a count of its own. Run it after every change of
  `online.dart`, `ladder.dart` or `server/`.
- The server: `node --test "server/**/*.test.js"`; how to play against the server on this computer is in
  `server/README.md`. `tool/site.js` builds the page for testers with the real server
  (`https://rimal-lists.rimal2.workers.dev`); an app for phones needs
  `--dart-define=API=https://rimal-lists.rimal2.workers.dev` in its build command, or it has no lists. Never test with
  the public names and secrets of `tool/friends.dart` on the real server.
- Rebuild art: `cd tool/art`, `npm install`, `npm run build`. App icons: `node icons.js`. A full build writes some old
  pictures again with other bytes: put those back with `git checkout`, so that a commit holds only real changes.
  Flags: `node flags.js` draws `assets/flags` from `art/raw/flags`.
- Browser build with the test hook: `flutter build web --dart-define=HOOK=true`, then
  `node tool/serve.js 8321`. The address options are listed in `lib/app/hook.dart`. Never
  publish a build made with the hook. The owner plays at the plain address, so test only with
  options in it: such a page has its own save. Never clear the storage of the plain page.
- The page for testers is https://v7s7.github.io/remal/ (branch `gh-pages`). `node tool/site.js`
  builds it into `build/site`, always without the test hook. Try it with
  `node tool/serve.js 8322 build/site /remal/`, then `node tool/site.js publish` puts it online.
  Set `FLUTTER` to the 3.50.4 program when plain `flutter` is another version.
- The page for testers is built as WebAssembly and as JavaScript (`--wasm`, 28 December 2026; the owner: "it is not fast as on phone"). WebAssembly needs about half the work
  for a picture: 24 instead of 12 pictures a second on a computer slowed down six times, 57 to 60 instead of 32 to 40 in Safari of the iPhone simulator. `web/flutter_bootstrap.js`
  says who gets it: Chrome and Edge by themselves, Safari from 26.2 on. Everybody else gets the JavaScript, so look at both after a new Flutter version.
- On an iPhone a game on the Home Screen has a memory of its own: it begins at zero, whatever he has in Safari. Only the login brings his progress there. Apple's window opens over it
  and closes by itself (tried on the simulator with `server/pretend.js`).
- iPhone, only on the Mac: `flutter build ios --release --no-codesign`, sign a copy outside the repo
  with the team's wildcard development profile, then `xcrun devicectl device install app`. For
  TestFlight: `flutter build ipa --release --no-codesign`, texts in `docs/testflight.md`. The Apple
  team is not in the project, and its ID is never committed. Upload only after the owner says yes.
- Android builds started by Claude on the Windows PC can fail with "Unable to establish loopback
  connection". Set `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<project>/build/tmp` for that
  command and create the folder first.

## Game

- Seven worlds with ten levels each: Desert Raids, The Pearl Coast, Sarawat Heights, Empty Quarter Nights, The Rains
  of Dhofar, The Black Harrat, The Arab Future. What worlds 4 to 7 brought is in `docs/new-worlds.md`. New enemies
  come one at a time: runners, birds, a giant (level 5), jumpers or shield men, chargers, and the
  boss in level 10. Beating a boss opens the next world.
- What he does himself besides aiming (`action.dart`, the owner: "don't make him just wait till he wins"). They join in one after the other: nobody to be seen and
  the next one comes sooner (from level 1), the big strike of his hero (level 2), a rush of small ones (3), a magpie with a purse (5), spice jars (7), and the boulder a
  boss holds up falls on his own head when it is hit (10). Each is explained once (`Profile.told`). None of it in a duel or on the friends' road of the day (`Sim.lively`),
  so old links and phones with an older version stay good. In the Daily Challenge and in the team all but the magpie, because there is no gold.
- The big strike: one round button, filled by time, by everybody he beats and most by headshots, about one in 25 seconds. Seven different ones: rain of
  arrows, three falcons, the big net, the push of the shield, the spear, four dogs, and the tracker's calm eye (all are slow, every hit is a headshot). All
  seven are worth about the same (enemies with 1.6 to 1.9 times the health). It stands on the side of the thumb that does not aim (`Profile.leftThumb`,
  measured while he plays), and a finger that begins on it aims on. The space bar on a computer.
- Because of all that the enemies have more health (`_handy` in `levels.dart`, `roadHandy` in `balance.dart`), so a player wins as often as before. The two weaker
  powers (Twin Shot and Piercing, below) took a little of it away again (`_fairer`), and the fairer headshots gave about 6% back (31 December 2026).
- The three upgrades on Home (weapon, fire rate, income) have **no last level** (the owner's wish: unlimited, "not only 999", and all of it balanced).
  Up to level 22 a level costs 55% more than the one before it, which goes with the 70 levels. After that the price rises exactly as the
  income does (`upgradeCost`), so a good run of the Endless Road always buys two levels or more, at level 22 and at level 100,000. All
  three at level 100 are about 15 hours of road, at 1,000 about 190.
- The three are worth the same: each level adds about the same share of what he has. Who buys all three evenly comes furthest after 10 and after 30
  hours, and who leaves one out falls behind (`tool/balance.dart spend`). More shots bring him nearly twice as far as stronger ones, so a level of
  fire rate adds a little less than one of the weapon. Without the fire rate even the 70 levels are too hard.
- Fire rate has no end either: his hand stops at the highest speed of the weapon, and all that is above it flies as more shots right behind
  the first one, at most three for one pull of the trigger (`Loadout.sent`), then as more damage of each (`Loadout.damage`). The screens show
  only shots that really fly, so from then on the row of the fire rate on Home shows damage. It counts in levels and on his own Endless Road,
  never in a duel or in the Daily Challenge.
- All prizes that come once a day (gift, stars of the challenge, prize of the week, a game with a friend, caravan, chest of the day) are a share of what a level of his three upgrades
  costs him (`Profile.dayWorth`, `grownGold`), **from the first level on** (the owner, 28 December 2026: "60 seems low, make it more if accounts getting more"), and at least a fixed amount: the
  seventh gift is a whole level. What can be earned again and again (missions, medals, flags of the road) grows only past level 22 (`levelWorth`), or the levels would get too easy.
  All prizes of a day together are about three levels. `tool/balance.dart whole day` plays the game with every one of them: 10 to 18% shorter, no more.
- The first levels are easy on purpose (the owner, 29 December 2026: "make the first levels easy to get 3 stars so the user likes it more"): fewer headshots and metres are asked for in
  world 1 (`heads` and `near`), and the enemies of its first levels have less health (`_handy`). Somebody who aims poorly gets 2.9 stars on average in levels 1 to 5 (before 1.4 to 2.2), then it
  gets harder step by step, and the whole game is as long as before. `test/levels_test.dart` holds it.
- Three stars for a level: win, enough enemies beaten with a headshot, nobody came too close. Check
  the goals with `tool/balance.dart stars`: weak and very strong players must both reach them. 10, 20 and 30 stars of a
  world bring gold and material.
- After every loss the enemies of that level get 6% weaker (at most 60%, so nobody is stuck for ever) until he wins it, and he is
  told.
- Gear: 42 pieces in seven sets (Traveller, Pearl Diver, Mountain Guard, Night Walker, Incense Trader, Master Smith, Inventor). Each comes from one known
  level, never by chance. Gold and the material of its world improve it, ten steps.
- Gear can be taken apart (the CEO, 29 December 2026; «تفكيك» on the chosen piece, `Profile.takeApart`): all gold that went into its steps comes back, the material is used up, and the piece
  stays his at step 1. So nobody loses gold on a piece he outgrows. A window says all three before he does it (`ApartWindow`).
- Hard mode: when the boss of a world is beaten, its levels can be played on hard for a medal, gold
  and material. More health (`hardHp`), and every sixth enemy is a strong one with a red tint. Check
  it with `tool/balance.dart hard`: a sharp player needs at most about 6 tries for a level.
- The enemy book pays fixed gold for beating enough of each enemy.
- Bosses get angry at half health and throw or call sooner.
- Then the Endless Road, where enemies get about ×1.6 health in every new world (×1.42 in the Daily Challenge, where
  the weapon stays the same).
- Seven heroes with three outfits each, and thirteen weapons. Heroes and outfits cost gold or are
  earned, and they are never drawn by chance.
- Every weapon is stronger than the one before it on a fixed ladder, so a dearer gun is worth its gold. Weapon and shown
  power: 0:40, 1:44, 4:48, 5:56, 2:60, 6:66, 3:72, 7:80, 8:86, 10:94, 9:102, 11:112, 12:124. The number is a promise:
  with 80 he beats enemies with twice the health that he beats with 40.
- Daily Challenge: everybody gets the same hero, weapon and road that day. Three goals in metres
  with gold he sees before, paid once a day. No gold on the way and no treasure, so progress gives no
  advantage. The table is in `daily.dart`; goals come from `tool/balance.dart daily`.
- Marks on the Endless Road: a gold flag at fixed metres (`roadMarks` in `balance.dart`) pays fixed gold
  the first time he passes it. After 2000 m there is one more every 250 m, without end, and each pays as much as a level costs him (`roadMark`).
  The gold goes into the run's gold at once, and a run he gives up keeps it.
- The week of the Daily Challenge begins on Sunday. Its stars add up to three prizes at 5, 10 and 15
  stars (`weekGoals` and `weekPrize` in `daily.dart`): gold and material of his newest world, paid at
  once. A beginner with a star a day gets the first, a good player all three.
- Duel (1 against 1): 90 seconds, the same road, weapon and strength for both, most points win. He
  plays, and his run goes to a friend inside a link (`#d=…`), which opens in the browser at once; in the app
  he pastes it. No server and no account. **Live** (`lib/core/versus.dart`, `Sim.clash`): in the same room as the team, two to four at the same moment (more in the next point); with one opponent each sees the other pale beside
  him, with his points. Equal for both, whatever they own. Each has his own road, but what one does well comes to the other (the owner, 28 December 2026: "who kills more?
  … not just waiting"): four headshots in a row (`clashEvery`) send an enemy to him, seen 1.6 s before at the edge; with a headshot he goes back. He brings no points. Whoever is reached is stunned
  for a moment, the other one gets 150, and nobody is out before the time is up. The last 30 seconds count double. Both have their big strike. Looked at: Tetris 99, Rush Royale, Clash Royale.
  Thrown out: one shared road, because the faster phone would win every enemy. After a change of these numbers: `tool/versus.dart all 60` (equal players win about half each, a
  sharp one about 68% against a middle one and 90% against a clumsy one, and each sends 12 to 23 enemies; 20 games are too few to tell) and `heroes 72` (every hero against the archer: 39 to 58%; the rain of arrows does a third more in a live duel, `clashRain`). A win over a friend brings no gold, so nobody has a reason to lose to
  himself. Ten trainers for those who play alone: computer players, and the game says so.
- **Up to four in one room** (the owner, 31 December 2026: "3 at the same time, 4, or 2v2 where they choose the teams, a bigger lobby, more fun"; `docs/four-friends.md` says why and what was
  thrown out). Three ways: «فريق واحد» (two), «كل واحد لنفسه» (two to four) and «2 ضد 2» (four; a tap on a friend makes him the partner). Attacks go to the opponents in turn (`Lineup.rivals`), nobody chooses
  whom he attacks and nothing goes to the leader on purpose. **All choose their powers at the same moments** (`clashPicks`), and the game stands still for all of them: nobody runs ahead of the others.
- **Two against two, what one has the other has too** (the owner's wish): both see the same three cards, a card of one works for both (`Sim.gifts`), and the big strike of one falls on both roads out of his own
  hands («فزعة!», `Sim.aids`, `Sim.mate`). The enemies are tougher for it (`pairTough`).
- **Weapon and time against each other** (the owner, 1 January 2027: "I don't know how the weapon is chosen", "can it be longer than 1.5 minutes?"). One amber button in the room shows both and opens
  one window: one of the eight weapons or "the game chooses", and 1:30, 2:00 (the usual) or 3:00 (`clashTimes`). The weapon is the same for all, never each his own. Whoever changes it changes it for all, and all say
  again that they are ready. A weapon is only a road that brings it (`seedWith`), a longer game has more powers (`clashPicksOf`). Links, trainers and the road of the day stay at 90 seconds (`duelTime`); use `Sim.length` in everything live.
- **A friend out of the room** (the owner's wish, 1 January 2027): «أضف صديقًا» stands at the feet of whoever is in none of his lists yet. One tap, the other one says yes, and both have each other in «ربعي»
  (`App.befriend`, words `add` and `added` between the phones). Everybody is asked once in a room. Not in the lists of the leaders: strangers could ask everybody there.
- **The shuffle** («اخلط», the owner's wish): three other cards, never one of those he just saw, once in a run and one more with every world of the Endless Road (`shuffleFirst`, `shuffleMost`). Free and the
  same for everybody, never for sale. Not in a duel by link: old links stay good. It is worth 2 to 3 more levels won out of 100 to somebody who always takes the best card.
- The trainers have a window of their own (`SheetKind.trainers`, `trainers.dart`; the owner, 30 December 2026: "how to beat المدرب, this is in the achievement but can't see it"): the ten on
  one road, what waits at 5, 8 and 10, and for the one he looks at the points he has to beat (`trainerScore`, written by `tool/trainers.dart`), the prize and the button. It opens from «المدربون» in
  «ربعي» and from every locked frame or picture that names a trainer, which then stands on top as his goal. A trainer who was beaten can be played again, without gold.
  Trainer 10 had the best run his road can give (nobody of 14 sharp computer players beat it). `tool/trainers.dart` now takes only roads on which at least 4 of 12 sharp players win, and at most 6 against the last one; `tool/trainers.dart 10` makes one trainer anew.
- **A goal is a way** (`WayButton` in `pages.dart`): whatever is locked and names a deed is a button to the place where it is done (`_way` in `home_screen.dart`: trainers, map, Endless Road, gift).
  Never write "beat X" without a tap that leads to X. Its words get smaller before they are cut off, because the number stands at their end. `test/trainers_test.dart` tries all of them.
- Together («مع بعض», `lib/core/team.dart`): two friends walk one endless road, live, **each with his own weapon, upgrades and gear** (the owner, 28 December 2026: before, both
  had the same). Whoever is much weaker is lifted to half the strength of the other (`teamLift`), and the enemies take less when the two are not equal, so nobody comes less far for
  walking with a beginner. No strangers, no chat (four fixed signs over the hero's head), no gold on the way, no medals, only their best distance together. When both hit the same enemy
  within a moment, the hit is stronger; both have their big strike, and two that begin within 1.5 s fall together and hurt 60% more (`joinTime`, `joinMore`). Jars, a rush and
  the boulder come too, but no falcon, net or dog of their own. It opens from «ربعي» on Home, and it is hidden in a build without the address of the rooms
  (`ROOMS=wss://rimal-rooms.rimal2.workers.dev`, online since 27 December 2026, from build 14 on). How it works: `docs/online.md`, part 6.
- The online prize (the owner, 28 December 2026: "maybe the online 2x points or something to make users want to play online"): three live games a day with a friend pay, in a team or
  1 against 1, the first one double (`onlinePrizes` in `balance.dart`: half of a level and twice a quarter, at least 100, 50 and 50). **Both get the same, whoever wins**, and three are the
  end of it: so nobody loses on purpose, and two phones of one player are no gold mine. A game counts from 30 seconds on (`onlineLeast`); whoever leaves it gets nothing. Gold and not points: the
  points of the lists have to stay fair for those whose friend has no time. Shown before he plays: a «×2» on «ربعي» on Home (after level 3, until the first game of the day), on the two cards
  there, the three prizes in the room, and on the result. «×2» stands beside the words, never beside the gold, because the first prize is double already.
- What brings him back (the owner, 28 December 2026: "like Subway, Candy Crush, Survivor.io"; looked at all three, and only what fits the halal rules was taken: nothing by chance, nothing for
  money, every prize seen before):
  - **The caravan** («قافلتك», `caravanLoad`, after Survivor.io): gold gathers while he is away and is full after 8 hours, about a third of a level. A strip above the three upgrades on Home, from the third
    level on. One tap, also before it is full, and nothing is lost by it. The clock moved forward and back brings nothing (`forgetFutureDays`).
  - **The chest of the day** («صندوق اليوم», `DayGoal`, after the word hunt of Subway Surfers and the daily tasks of Survivor.io): his gift, the challenge, three runs of any kind and 25 headshots, never
    anything that needs a friend. It stands on top of the missions with its gold, and the missions have the red sign when it is ready. No new button on Home.
  - **The win streak** («سلسلة الفوز», `rowCharge`, after Candy Crush): new levels won one after the other fill his big strike at the start of the next one, 40, 60, 80, then 100%. A loss or beginning again ends it, and
    the pause screen says so before. Levels he has won before neither count nor hurt. It only helps in levels, never where people are compared.
  Thrown out: energy or waiting before he may play, a wheel or a chest with unknown content, saving a streak for money, and a sign that never goes away.
- **Everybody walks forward** (the owner, 1 January 2027). Before, he could switch all players between forward and back while they play; the card is gone from his page, the app no longer
  listens, and the server tells older builds `ahead`. The way for such switches stays (`SETTINGS` in `server/live.js`). His page (`lib/app/live.dart`) shows how
  many play. It stands in his settings; the server decides who is an admin, since 27 December 2026 the two Apple accounts he named (`docs/online.md`, part 7).
  The rules and the drawing still know the way back (`Sim.back`, `groundRun`, `App.back` for tests and tools): do not break it, but nobody sees it.
- Pictures for the profile (`lib/core/faces.dart`): 19 for gold in rising steps (100 to 20000), nine for a clear deed (bosses 1, 2 and 7,
  trainers 8 and 10, 100 and 160 stars, 1000 and 2000 m), never by chance, and they change nothing in a run. On the wire and in the save a picture is its place in the list,
  counted from 1, and 0 is his hero's head: new ones only go to the end, and he sees them in the order of `faceOrder`. The art is `assets/images/av_<id>.webp`, 256×256, a bust
  with its own background, face covered, cut by `node build.js faces` from the five sheets in `art/raw/avatars` (`people` from Gemini, the others from
  ChatGPT) with a middle and a side for each, so that every head has the same size. The racing driver is a painting of his own since 30 December 2026 (`driver.webp`): he was a bare helmet, and the
  CEO and a tester found that he did not fit; whoever joins them wears something Arab. `node build.js profiles` cuts the heads of the heroes. `Avatar` and `FacePic` load it when it is needed; never draw one with `Pic`.
- Profile: name (12 letters), his picture (or his hero's head) in a frame, duels won. Frames are earned, never by
  chance: trainer 5, trainer 10, seven gifts in a row. The three cloth frames are the owner's own pictures
  (`art/raw/frames`).
- Days in a row: two rest days protect the row, every seventh gift brings one back. Never for sale.
- Friends' lists (hidden in a build without the address of the server, `apiAddress` in `lib/app/online.dart`): the week counts points on
  the road of the day (duel rules, 3 counted tries, best 5 days of 7), the month the furthest metres on the Endless
  Road. They bring medals, never gold. `ladder.dart` and `server/lists.js` hold the same numbers.
- What players read about their data: `web/privacy.html` and `web/terms.html`. The live database lies in Western Europe (France at present), and the page says so. What Bahrain's data law
  asks for stands in `docs/handover.md`. When the server stores something new or moves, both pages change.
- The server is safe against small programs (`docs/online.md`, "Before many players come"): limits for a phone and an address, reports only from
  who has really played, secrets that end with signing out. Hidden names: `node server/names.js`. The weekly copy of the live database
  (`server/backup.mjs`) lies in `~/Rimal2-Backups` on the Mac and never goes into the repo.
- Login (Apple, Google) is optional and only saves his progress; nobody is asked at the door. A small window asks after his third level (`Cloud.askAfter`; a tester, 30 December
  2026: before, only after the first boss), at most three times and days apart. It is on since build 10:
  the button is there only with `APPLE_LOGIN`, `GOOGLE_WEB` and `GOOGLE_IOS` in the build command. The web page has a way of its own (`away.dart`, the page goes to Google or Apple and comes
  back), with its ids in `tool/site.js`. How
  it works and what is missing: `docs/online.md`. Anything new in `Profile.toJson` that belongs to one phone or is secret goes into
  `_ofPhone` in `cloud.dart`.
- The app uses the iPhone and Android parts of `google_sign_in` and not the package itself: its browser part loads a script of
  Google for everybody who opens the page.
- The server is online since 25 December 2026, on the free plan of an account that only the game uses. The plan for many
  players is in `docs/online.md`.
- **Furthest metres in the lists too** (the owner, 1 January 2027: "so the user can continue to compete on the no-end run"): two buttons below the tabs of the leaders, «النجوم» and «أطول طريق», for friends,
  country and world; the countries have only stars. The server counts nobody with more than 12,000 m (`FAR` in `world.js`; computer players with 100,000 levels come 5,600), and below the tenth a place is counted in
  steps of 25 m. Like the stars they are not checked: no gold, no medals. An older server sends none, and then the buttons are not there.
- Lists of countries and world: by stars, online since 26 December 2026 (`WORLD` in `server/wrangler.toml`, see
  `server/README.md`). Stars are not checked, so these lists never bring gold or medals. A new level or another way to win stars
  changes `mostStars` in `server/world.js`.
- Countries are shown with their flag (the owner's wish). Saudi Arabia and Iraq get a palm tree in place of the holy words.
  He chooses his country himself, once in 30 days. Without the lists of the world on the server the page shows only his friends.
  A reported name is hidden on his phone at once (`Profile.hidden`).

- **Whose shot is it?** (the owner, 1 January 2027: with his brother on one road he took the friend's shots for his own and aimed too low.) Everything of the friend is teal and pale: the trail of his shots, his name, his
  numbers, and it lies behind his own. What is his own is golden and strong, with larger dots that reach further, and «أنت» stays over his head (`_isHis`, `_hisColor`, `_myColor` in `run_game.dart`). Any new weapon has to
  keep this. Only on one road: in a duel and in 2 against 2 each has his own.
- **Nobody sees slow motion because of somebody else's phone** (the owner, 1 January 2027). It was not the line: a phone that shows 18 pictures a second slowed both down to 90%. Now a live run always goes with the
  clock (`RunGame.longestLive`), and a phone that is behind goes a little faster instead of the other one slower (`_pace` in `team.dart`). `dart run tool/team.dart speed 4` measures it, `test/team_test.dart` holds it. When the
  friend's calm eye slows the enemies, a banner says that it was he.

## Movement comes first (the owner's rule, 27 December 2026)

- "Animation and perfect movement is priority." Nothing that moves is finished before it has been looked at large and slow, picture by picture
  (1/60 s apart), with every hero, forward and back. A still picture that looks right proves nothing.
- What flies was let go by somebody: a hand takes it, holds it and lets it go, and it leaves from exactly there. Nothing appears in the air, nothing
  jumps, nobody goes on with something else while he throws.
- For the arrows: `flutter test tool/arrow.dart` (`SET=draw|fly|hit|strike`, `HERO=0,4`, `ARM=0`, `RATE=0`, `AIM=0.5`, `FOE=kite`, `BACK=true`), then
  `renders/arrow`. His arms alone: `tool/bow.dart`, then `renders/bow`. After every change look at a slow bow, a fast one (`RATE=22` and `400`), a gun (`ARM=4`), a hit and
  a strike.
- His drawing arm is a puppet: upper arm and forearm are cut out of a painting of their own (`art/raw/heroes/<name>_rig.webp`, `node build.js rigs`, which also writes
  `lib/game/arms.g.dart`). So it takes the arrow out of the quiver, lays it on the string, draws and lets go in one movement. When a hero is painted again, his `_rig` has to
  be painted again too, and all three outfits looked at.
- When he aims up or down his waist bends (`waist` in `hero.dart`): belt and legs stay where they are.
- He aims down to 60° (`aimDeep`; the CEO, 29 December 2026: players said some monsters slip through). With the old 30° nine of 49 could not be hit up close, the crow not nearer than 65 units.
  Only a duel by link keeps 30° (`Sim.aimLow`), so old links stay good. He bends only so far (`bendOf`, a little more with a gun, or his coat opens), and his arms go down the rest;
  `Sim.muzzle` counts exactly the same, so the shot still leaves from the weapon. From 10° below level on the finger turns him
  faster and faster (`_close` in `run_game.dart`; 30 December 2026: players still said that the arrow does not come down, because the finger needed 70% of the height of the screen and ran
  out of it at 38°). Now it needs 40%, and far enemies are aimed at as finely as ever. A quick swipe comes in a few large
  pieces, so `dragAim` takes two units at a time: quick and slow go equally far. `test/aim_test.dart` tries every enemy, hero, bow and gun.
- The spear of the knight stands in the sand where it comes down, trembles, and the sand covers it. Thrown flat, it slides over the sand as far as the rules let it hit somebody
  (`_spearAt` in `action.dart`). Before, it flew on below the ground.
- A quick archer (faster than `quickRate`, 2.35 shots a second) does not reach back: the next arrow turns out of his fist and onto the string in one movement. None waits
  below the bow meanwhile (the owner, 28 December 2026: "one arrow hangs"). Extra shots lie on the string together. Only for the rain he keeps bundles in his hand.
- The big strikes come out of his hands (`throw.dart`): three bundles of arrows for the rain, the spear like a javelin, the net swung once over his head, the shield from his back.
  With a gun he shoots three times into the sky for the rain. So long he does not shoot (`Strike.busy`). What is thrown leaves from where the hand is.
- An arrow stays where his enemy is painted, not where the rules count the hit (`Outline`, made by `flutter test tool/outlines.dart`: run it after a new painting of an
  enemy). It goes in, trembles, keeps its own angle and moves with the wing or the tail. From shields, stones and jars it glances off and falls.
- No ring when the string is let go, and the white dots lie behind him.
- First the cause, then what follows from it. Nothing comes down that has not gone up and out of the picture before, nobody is hit before something is at him, and what
  comes down is what went up (with a gun it rains balls, `ic_strike_rain_gun`). The owner saw the rain fall while his arrows were still rising, and then steep arrows after
  a flat shot ("aim up more, so the arrows like real coming from the arrow sent", 27 December 2026). Ask this of every new effect.
- So the rain is one real flight (`_Sky` and `_Drop` in `action.dart`): he aims up 73 degrees (`rainUp`), pulls three times (`rainWaves`), nine arrows each, and the same 27
  come down after `rainFly` seconds on the same curve, slower at its top and faster below. The top follows the height of the screen, so that all three bundles are gone before
  the first arrow comes back. High above the picture each enemy gets the arrow that would land closest to him; it follows him as he walks and stays in him.
  `test/action_test.dart` plays it on a phone, a tablet and an upright phone, `test/motion_test.dart` ("the rain") watches his hands and arrows with every weapon.
- Aiming high, his back leans only a little (`leansBack` in `hero.dart`), his arms lift the weapon the rest (`HeroPainter.raised`: the bow arm turns in its shoulder), and his
  head looks up. `flutter test tool/bow.dart --dart-define=UP=1.3` shows it large, for bows and guns.
- A strike begins once for the eye and the ear, also when its picture is over before the strike is (`strikesSeen`, `test/action_test.dart`). After a change of the times in
  `Strike` film all of it to its end: the rings and sounds of the net once began again 21 times.
- Shadows turn and grow slowly, also while one world becomes the next (`test/shade_test.dart`).
- `test/motion_test.dart` checks all of this for every hero and weapon: no arrow appears in the air, every shot leaves from the string, no hand jumps, also in a strike,
  and no arrow hangs beside an enemy. When it fails, the movement is wrong and not the test.

## Look

- Painted cartoon with a thick dark ink outline. The hero wears a white thobe, a rust-red vest,
  and a ghutra with a black agal, and his face is covered.
- The logo is `art/raw/logo.webp`, given by the owner. Never redraw, recolour or crop it.
- The other heroes are the Falconer, the Nokhatha, the Tower Guard, the Knight, the Hunter and the Tracker. All have
  their faces covered.
- Panels are parchment in a leather frame with gold stitching and eight-point stars.
- Ink `#3A1D0E`, brown `#6B3A1C`, cream `#FFF4DC`, gold `#FFC94A`, loading brown `#5B2A20`.
- Buttons: red for the main action, amber for the second, teal for going back or choosing,
  green for buying, grey for off. The exact colours are in `Look` in `lib/ui/kit.dart`.
- Lalezar for headlines, numbers and buttons. Rubik for reading text. Both are under the Open
  Font License.
- Numbers always run left to right, also in Arabic ("11%", not "%11"). `S._t`, `Words` and
  `InkWords` handle it.

## Halal rules (the owner's decision)

- Every face is covered (ghutra, mask, helmet). Eyes, nose and mouth are never shown, but nobody
  is drawn with an empty face either.
- Modest clothing for every character. No women's figures shown in a revealing way.
- No gambling: no lucky draws, loot boxes, spinning wheels or paid chances. Players always see
  what a thing is and what it costs before they get it.
- No alcohol, no idols or worship, no magic, sorcery or fortune-telling, and nothing that
  touches the Prophets, the Companions, the Quran or acts of worship.
- No blood or gore. No music, and no melodies or instruments in the sound effects.
- Nothing living is burned. Thorn Tips replaced the fire power. Muzzle flashes are fine.
- No weapon is named after gold.
- No words like luck, chance or jackpot. Treasure comes after fixed counts (`balance.dart`).
- If it is unclear whether something fits, ask the owner.

## Decisions

- The stage is at least 880×440 units and grows to fit the screen. An upright screen turns it 90°.
- A phone that folds open is nearly square (`StageFit.square`). Android shows a game that asks for a wide screen there with a black bar (seen on a photo of the CEO's friend), so on such a screen
  the game takes every direction (`didChangeMetrics` in `main.dart`) and is not turned. `SET=sizes` shows it as `fold` and `foldwide`. Not yet seen on a real one.
- A new game begins in Arabic on every phone and in the browser (the CEO, 29 December 2026). English is in the settings. Whoever plays already keeps his language.
- On wide phones the extra room goes behind the hero, so enemies always appear off-screen.
- A screen that shows panels over the game uses `StackFit.expand`. Without it the game shrinks
  to the size of the panel.
- Slow phones get fewer effects, not a lower resolution.
- Drawing for slow phones: no `BlendMode.multiply`, `screen` or `overlay` in the run (they copy the
  whole screen; `modulate` and `plus` are cheap), and no colour filter on gradients or tiled
  paintings.
- Never give `drawImageRect` or `RawImage` a colour filter directly: Android's renderer then draws
  a thin frame along the picture's edge. Scenery has 8 clear pixels around it, and `_tinted` cuts
  half of them off. Menus tint a whole layer (`Pic`).
- Every screen that handles Back itself has a `PopScope`. New Android versions skip the game's
  own Back handling without it.
- Sound uses Android's game channel, so the volume keys work and the player's own music keeps
  playing.
- In a browser all sounds share one way to the loudspeaker (`voices_web.dart`, `sfx.dart` stands over it and `voices_phone.dart`). `audioplayers` opened
  one for each player, 73 of them, and a browser gives a page only about 50: 23 failed and those sounds were missing (30 December 2026).
- On phones the sounds have a small player of their own (`SoundBank` in `ios/Runner/AppDelegate.swift` and `MainActivity.kt`; the owner, 1 January 2027: "the sound sometimes is not syncing").
  `audioplayers` asked three times for each sound and first wound back one that still played: 50 to 145 ms late on a Mac, once a whole second. Now one message starts it, 13 to 24 ms in the simulator.
  Never use `audioplayers` again. Every sound file has to be 32,000 a second, one channel, 16 bit (`test/voices_test.dart`).
- These numbers are ours, not from the original design: fire-rate caps 3.2 (bow) and 1.9
  (musket), knock-back ×0.2, and the enemy mix.
- The owner finished the old game quickly and asked for a harder one. Now the bots need about 39
  minutes of pure playing (sharp) to 69 (clumsy) for the first 30 levels, and 105 to 175 for all 70. The first three bosses take a
  clumsy player about 4, 8 and 6 tries. Run
  `tool/balance.dart whole` after every change to the numbers.
- The ladder of the weapons is in `weapons` in `balance.dart`: `power` is the shown number (`weaponPower(id)`), `raw` how strong
  the weapon is without help, measured by `tool/balance.dart power raw`, and `might` follows from both and multiplies
  the damage in `Loadout.damage`. After a change of a weapon's numbers, or of what a hit does, measure `raw` again (`power raw 9 12`: only these). The second bow is a
  little better than it says, so that nobody lost strength when the ladder came.
- The ladder does not count where everybody gets the same weapon: in duels and the friends' road (`Loadout.fair`) and in the
  Daily Challenge (`Loadout.lent`). So old links, the trainers and the daily goals stay good. The enemies climb with
  the weapons only in levels (`_ladder` in `levels.dart`) and on his own Endless Road (`lapHpOwn`).
- **No music**, by the owner's decision. Short sound effects only.
- Feet stay where they stand: the legs of every enemy are cut out of his painting (`rig.dart`), and `Walk` takes exactly the steps his speed asks for.
  He walks over a ground that comes toward the hero, because the hero walks too (`Sim.ground`, `groundPace` in `balance.dart`; slower than the slowest
  enemy, or that one would walk backwards). In duels and on the friends' road the ground moves as it always did (`Sim.slid`), so old links stay good.
  `test/motion_test.dart` checks that no standing foot slides.
- Everybody who stands on the ground has a dark place under his feet and a soft shadow (`_shadow` in `run_game.dart`): the sun stands low behind the road, so it falls
  toward us and away from the sun (`Scenery.shade`), longer toward the evening, weaker by night and in the rains. It begins at the feet, never as a spot of its own below them.
- His own steps follow the speed of the ground (`HeroPainter.strideAt`, `Steps`), heel first, with a cloud of dust behind each foot and prints in the sand,
  in the colour of each world. The dust is drawn behind him (`Bit.under`), so his feet stay to be seen.
- He begins a run with a calm walk (the CEO, 27 December 2026: "a few quick steps at the start, that should not be"). Before, he ran at up to five times his
  pace whenever nobody was to be seen, and at the start nobody ever is. Now the first enemy stands just outside the picture when the run begins (`_begin` in
  `action.dart`), and in a level his steps never change: only the time of the road goes by faster (`Sim.calmRoad`, `haste`). On the roads that count
  metres he still hurries, because flags stand there and have to come with the ground, but he begins and ends it softly, and only when it is worth it
  (`hurryFrom`, `hurryEase`). `test/action_test.dart` ("his steps") plays all levels and both roads, forward and back.
- A headshot: white flash, a star of rays, sparks along the way of the shot, a short jolt, its own sound that gets heavier with every one in a row, and the
  damage as a number, one for each enemy. No words over it and no banner for a row of them (the owner's wish, 27 December 2026). No blood, no melody.
- When he wins, the weapon is held over his head and lies behind his fist (`HeroPainter.win`).
- The pages of «مع بعض» are the evening desert itself: he stands there, beside him the dark shape of the friend who is missing.
- **The end of a level** (`results.dart`, `crest.dart`; the owner, 29 December 2026: "design it perfectly, and maybe the stars appear better"): the stars are the main thing. They fall from the side of
  the player into their empty places on a leather crest, the large one in the middle first: it is for the win, so also a single star looks good. Each presses in, throws sparks and sounds heavier than
  the one before (`star1` to `star3`, the same height, no tune). Then the word on the ribbon, then the gold is counted, then the rest: nothing comes before its cause. With all three: «ممتاز!» in gold,
  a light over the stars and gold leaves. Under each star stands what it was for; a missing one stays empty and says it in red, and "try again" carries a star. At most two lines more (`_notes`,
  the most important first). A tap shows all at once, the buttons work from the first moment, and with "reduce motion" the stars are simply there.
- A star looks the same everywhere (`StarMark`): the painted one of `ic_star`, or its empty place (`star5`, measured on the picture). When it is painted again, measure `_star` in `shapes.dart` again.
- Nobody should wait: before December 2026 a good player had nobody to shoot for a third of level 2 and a fifth of level 4, now 6 and 5%. Looked at for it:
  Kingdom Rush, Archero, Heroes Charge, Grow Castle, Arrow a Row. Thrown out: holding the finger for a stronger shot, and a button for double speed.
- Big words over the fight wait for each other: the name of a new enemy, a finished mission and tips stand in a row (`_sayNext` in `run_game.dart`), and only a
  boss, a rush or his own success goes first.
- A strike hits everybody with one number each (`Ev.hit` with the id `strike`), and the number grows with every further hit. Goals for headshots are lower where a
  strike takes many enemies away.
- Nobody is flipped over when he is beaten (the owner's wish): `fall.dart` has a fall for each kind (animals sink on their legs, camels kneel, men
  fall on their back or front, birds tumble down, insects curl up, stone men burst, the sand giant falls into a heap). Then he sinks into the sand.
  The hero's own fall is one movement through three paintings, without a blend (that showed him twice).
- **Everybody has a look of his own** (a tester, 30 December 2026: "they are repeated"). Six giants had the painting of the small one, only larger in a run, and the book shows all in one
  size, so nine pages looked like copies. Now each giant has colours of his own on the same body (`own` in `EnemyDef`, `tool/art/giants.js`, `node build.js giants`), giants and bosses stand
  larger on a gold card, and who has a round shield holds it on pages too (`FoePic`, `buckler`). `test/book_test.dart` fails when two pages look the same. After a new enemy look at the
  whole book at once (`SET=book` of the shots), not only at him.
- What a picture shows is what he has: armour that broke stays broken (`en_beetle_broken`, `en_eagle_broken`, `en_smith_broken`, `node build.js armour`;
  `_asNow` in `run_game.dart`). The eagle wears no helmet, because his head is where he is weak. A fennec comes out of the camel's box small and
  unfolds (`_Feel.out`): the box is smaller than it is. On pages an enemy is a `FoePic` and never a `Pic`: who throws boulders holds one there too.
- A stone has one size in the bag, in the sling and in the air (`stoneW` in `slinger.dart`; the owner saw a small one painted and a large one
  fly). The slinger's sling is not in his painting for the run (`en_slinger_bare`, `node build.js slinger`): the game turns it and lets
  the stone go where the rules begin its flight.
- Movement has no jumps: hands, aim and feet blend between pictures, and
  `test/motion_test.dart` checks it at the highest fire rate for every hero and weapon. Bows
  faster than 2.35 shots a second skip the reach to the quiver.
- The pages were chosen by the owner from designs on 26 December 2026: Home with a leather bar (shop, gear, weapons, leaders,
  levels), his picture at the top, a world card and one big Play button. The three quick upgrades (weapon, fire rate, income) stand
  on Home itself, on the end side, one tap each: the owner wanted them back there, so they have no page. They show name, level and price; what it is now and what the next level brings ("260 › 271")
  only after he switches on «أرقام التطوير» in the settings (`Profile.upNumbers`; the CEO found them too much, 1 January 2027). Who holds a button buys on, faster and
  faster (`Chunky.hold`). Large prices are short and rounded down (`brief`: "473K", "7.49M"), and when a step is too small to be seen in them, it stands beside the number ("1.23M +342"). The gift, the challenge of
  the day and the missions are a row above the world card. What opens from the bar is a full page (`GamePage`), not a
  panel; `SheetKind.page` says which. Pages lie on each other in `HomeScreenState`, and Back goes one step back.
- Leaders: one list over the whole page from the first to the last, the first three with medals. The owner found the steps with three heroes
  confusing: he saw the rest only after a tap. His own line says what is missing to the next one, in the list when it can be seen at once, else
  below it. Countries stand there with flags. A stranger has no duel button, only "Report".
- Gear: he taps a place on the hero, then one of the seven pieces for it.
- Weapons (a tab of the bag, with its own button in the bar): all 13 as small cards, the weakest first, and one large beside them. The
  owner did not want one number that only says "higher is better": every weapon has two lines, damage and speed, each with a bar
  and its number (`StatLines` in `numbers.dart`, small ones on the cards of the shop). A bar is full at the best of all 13 with his
  upgrades, a mark shows the weapon in his hand, green with ↑ is what he would win and red with ↓ what he would lose. Damage is
  one pull of the trigger: three balls of 89 are "3 × 89" and 268. "Good against" follows from the numbers of the weapon
  (`goodAgainst`), so never write such words by hand.
- Lists, challenge and profile stay simple (the owner: "simple and clean, not too advanced"). A line of a list is place,
  picture, name and one number; a tap on it opens the friend's profile. A profile has four boxes: furthest metres on the
  Endless Road, medals (on his own page those of the hard levels, "12/70", and beside them those of the friends' lists once he has one; 1 January 2027: he missed his), stars, duels won. One red button on a screen, at most one line that explains. Anything new
  goes behind a tap, not into the line.
- Friends are called «ربعي» or «أصدقائي», never «رفاجي» (the owner's word).
- A run has three separate rows of random numbers (`Sim.rng`, `cardRng`, `hitRng`): the road, the power
  cards and the hits. What a player hits never changes who comes next, so everybody meets the same
  enemies in the Daily Challenge and in a duel. Whoever a boss calls uses `hitRng`.
- The rules use only `exact.dart` for sine, cosine, angles and powers. Those of `dart:math` differ a little
  between phones and browsers, and a duel would come out differently.
- A duel goes in steps of exactly `duelStep`, without slow motion. A run is the aim of every shot and the
  powers he chose; the points are counted by playing it again, never read from the link.
- With a friend only the aim of every shot, the chosen powers and the moments of the big strikes go over the line. Each phone plays the whole run and corrects itself when a shot of the
  friend comes late, so his own shot never waits. Therefore nothing in the rules may depend on which of the two this phone is (`Sim.seat` is for
  the screen only), a new field of `Sim`, `Fighter` or `Enemy` has to be copied in `take` and counted in `print`, and a run with a friend is never
  slowed down or saved.
- A friend whose line breaks: 10 seconds, then the other goes on alone against enemies for one, and he can come back into the same run.
- On an upright phone the keyboard covers the right half of the stage (`Stage.upright`): put text fields on
  the left there.
- Shots a second always have two digits (1 January 2027: a player read 3.83, bought a level and read 3.8). A number may never look smaller after he has paid; `test/app_test.dart` holds it.
- Every number a screen shows about strength comes from `Loadout` (`damage`, `fireRate`, `headMul`,
  `goldMul`) through `lib/ui/numbers.dart`, the same code the run uses. Never write a second formula
  for a screen. Damage is shown ten times as large, so a new player starts at 10.
- A button that buys something says what it adds ("+5") next to the price. The bag shows the six
  totals of the hero as he is, and next to them what the thing the player looks at would change
  ("42 › 48"). Weapon level and fire rate from Home count for every weapon, and the bag says so.
- A result of the Endless Road or the Daily Challenge can be sent as a picture with words and a
  link (`share_plus`). The link is `gameLink` in `lib/app/share.dart`: now the page for testers,
  to become the store link at release. Sharing never pays gold or anything else.
- The way bar in a run follows the language: in Arabic it fills from the right.
- The sand giant is a puppet (`lib/game/golem.dart`). His one painting is cut into arms, legs,
  head, body and the arch on his back when it loads, along lines given as fractions of the
  painting: when he is repainted, draw the lines again. The rules know nothing about it, so his
  head stays where a headshot is counted, a foot is always on the sand, and the boulder comes up
  behind his head to the place `sim.rockAt` throws it from. `test/golem_test.dart` checks that.
- Headshots in a row are counted on the screen from the second one (`_Streak` in `run_screen.dart`):
  the count, what it adds to the gold of a kill, and a bar to the golden chest at every tenth. The
  Daily Challenge pays no gold, so there it only counts.
- A flag stands in the sand at the best distance on the Endless Road (red), at its marks that still
  pay, and at the three goals of the Daily Challenge (gold, with a star). `_drawFlags` in
  `run_game.dart` draws them in code. Under the way bar the run names what stands next.
- The Daily Challenge button on Home has the red sign until today's road has been walked. After a won
  level the result names the star prize of its world when at most three stars are missing.
- Every window stands in the middle of the screen (`BesideKeys` in `pages.dart`; the owner, 28 December 2026: "some stand at the side"). Only on an upright phone with the keyboard open
  does it move to the left.
- Friends have **one room** for all ways (`Meeting` in `together.dart`, `Play`). It stays until he taps «إلغاء الغرفة»: he may look at his gear, buy, play a level or
  have the phone close the game, and comes back into the same one within three hours (`App.roomHours`). So long its sign «1 من 2» or «3 من 4» (`RoomPill`) stands at the top of Home, of every page
  and in the pause window; one tap brings him back. Two of one group find each other without a code (`pairRoom`), and a whole group too (`groupRoom`). "Again" keeps room and teams, and small stars over the names count the wins.
- No bare countdown: every number that runs down says what happens at its end («تكمل وحدك بعد 5 ثوانٍ», «اللعبة تختار لك بعد …», `RunNews`). The owner had seen one and did not know what it meant.
- What goes to another phone goes at once, and what comes from it is shown as soon as the line allows (`liveBeat`, `liveLag`). The delay the owner felt was not the line (0.13 s) but our own waiting (half a second).
- When the friend leaves a live duel, he has won at once; of three or four the others play on, and whoever left stands last. When the line only broke, nobody has.
- The big strike of the friend comes out of his own hands, also on the other phone (`_shows`, one for each of the two), once, whatever is played again (`strikesShown`), and his name is
  gone so long, because it stood over his raised hands.
- Panels close through `Shown`, screens change through `StarDoor`. Show and hide new panels the
  same way.
- The iPhone's renderer keeps no picture of a layer: it draws everything on the screen again in every
  frame. So the frame of a `Panel` is painted once into a picture (`_PanelPainter` in `kit.dart`), and
  `StarDoor` holds the old screen still as one picture while the next opens over it (`_Still`).
- Powers for his falcon, net or dog (`Power.claw`, `Power.call`): only a hero who has one is offered them, at least one in every second
  offer, and the card shows the animal itself. New powers go to the end of the enum, because a duel link stores their number.
- The three helpers have three different jobs (the owner's wish: not all the same, and not only "stronger" and "faster"). The falcon strikes, birds
  first. The net holds the closest ones where they stand (`netWide`). The dog guards him (`Hound` in `sim.dart`, painted by `hound.dart` from one
  picture with real legs, `node build.js hound`): it is always beside him, runs at whoever on the ground comes closer than `houndNear`, bites,
  holds him where he is and comes home. It pushes nobody (the CEO, 29 December 2026), and a heavy one breaks loose sooner. It stands beside him on Home and in the bag too (`HeroView.dog`).
- Nobody comes for nothing: when the enemy a helper comes for is gone before it arrives, it turns to the closest one who is still alive
  (`Ev.turn`, `_Flight.turn`), and with nobody left it comes again at once instead of after the whole pause.
- Training for gold in five steps (`trainPrices`, window in `training.dart`, opened beside the hero's name in the bag): every step teaches one
  thing (`Lesson` in `sim.dart`, `Loadout.knows`), and the window lists all five with words. The falcon strikes twice, breaks shields, strikes harder,
  comes sooner, hits all around. The net pulls birds down, is ready sooner, drags back, holds longer, stays on the sand (`Trap`). The dog barks,
  fetches chests, rests less, catches stones, saves him once in a run. Training counts in levels and on his own Endless Road, never in a duel and
  never in the Daily Challenge (`Loadout.training`), and the window says so. After a change of these numbers: `tool/balance.dart heroes`,
  and measure the goals of the Daily Challenge again (`daily`), where the untrained animal does count. `test/helpers_test.dart` plays all of it.
- The two powers for them are different too: claw makes the falcon stronger, puts thorns into the net and lets the dog hold longer; call
  brings the falcon sooner, makes the net wider and lets the dog take one more before it rests.
- The card of Twin Shot shows how many arrows or bullets fly now and then, "2 › 4" (`Sim.volley`), with every weapon. The pause screen says it too.
- Twin Shot and Piercing were too strong (the CEO, 27 December 2026, like Archero): all arrows of Twin Shot together are worth 175, 250 and 300% of one
  (`twinShare`), and a shot keeps 75, 66 and 50% of its strength behind the first, second and third enemy (`pierceShare`). What a weapon goes through by itself
  costs nothing. The cards and the pause screen show these numbers. Not in a duel and not on the friends' road (`Sim.lively`).
- **Weights** (the CEO, 29 December 2026: "the push-back is too strong, he goes back faster than he comes"): every enemy is light, middle or heavy (`Weight` in
  `balance.dart`, by his `rank`, or `heft` where he looks different; bosses have a weight of their own, the heaviest). Before, every hit pushed and stopped him as much as the first one, so with fast
  shots even a boss walked backwards. Now a hit takes something from his way only as long as he gives way (`Enemy.give`), and that grows again only with his own steps: whatever the weapon and the
  powers are, everybody comes on, and nobody is held by shots alone. The big things (shield, spear, net, dogs) take `Weight.moved` of their strength. `test/weight_test.dart` plays every enemy
  against the fastest weapons. The book shows the weight with one, two or three bars and says what it does, and his body leans back by it (`_sways` in `run_game.dart`).
- Because nobody can be held back for ever, fewer of them come from the second world on (`calmFlow`), and each brings so much more gold and experience. So a run pays what it did, and the
  game is as hard as before (`tool/balance.dart whole`). Heavy Shot was hardly worth taking and now also hits harder (`heavyHit`).
- Whoever is held shows why: the dog stays at him and pulls (`_Feel.tugs`), a net lies over him, or he sees stars. The four dogs of the big strike each stay with the last one they bite until he breaks
  loose, and then run on (`_moveHunter`). Who is caught in the middle of a leap comes down first (`Sim._lands`) and braces himself with small steps (`Rig.calm`): a galloper's legs hung in the air.
- The weights do not count in a duel by link and on the friends' road (`Sim.armed`), so old links stay good.
- **One pull of the trigger is one headshot**, whichever of its shots hits the head (a tester's film, 31 December 2026: the upper ball of Twin Shot hit the head every time, with
  star and number, and the row stayed empty, because only the first ball counted and that one hit the shield). The extra arrows of Twin Shot and the outer balls of a scatter gun
  (`Shot.extra`) make the row longer like the first one, but only the first one can end it, and not when another of the same pull hits the head in the same moment (`_onItsWay`). What a
  shot hits after it has gone through somebody still neither makes the row longer nor ends it (`Shot.side`). So what the screen shows as a headshot always counts.
- **A head is as high as it is painted** (`crown` in `EnemyDef`): helmets, ears and crests count, horns, wings, flags and tails do not. A ball whose edge touches the top of a head has hit
  it (`shotEdge`), and nobody can be shot through the neck (`_shoulders`). After a new enemy or a new painting: `flutter test tool/heads.dart` (`--dart-define=CLOSE=true` for the heads
  large), then `renders/heads`; red is painted and cannot be hit. None of this counts in a duel by link and on the friends' road, so old links stay good. `test/heads_test.dart` holds it.
- **The head that counts is the head that is drawn, at every moment** (the owner, 1 January 2027: "some enemies, the headshot is not in the head"). In the still picture most were right, but in a leap, a
  dive, a pounce or before a charge the whole painting turns or is pressed together, and the rules did not know it: the gazelle's head was two heads away, the big hawk's too. Now both take it from one place
  (`Sim.rock`, `Sim.press`, `headOf`): never turn or move a whole enemy in the drawing alone. All heads were measured again on the paintings (bear, wolf and lion were too small, those of the birds too low, over
  the man with the club the air counted). Quick hits add up no longer (`_Feel.knock`): under fast shots he lay back by 23 degrees. The star of a headshot always stands on the head (`_onHead`).
  Measure it with `flutter test tool/headmove.dart` (walking, acting, hit in the body, in the head, and quickly); `test/heads_test.dart` holds it for everybody. Old links keep the old heads (`headsBefore`).
- Who runs, charges, dives or leaps goes on when his body is hit (`Enemy.runs`); before, every hit made him stop for a moment. A headshot, the net, the dog or a big strike
  ends a charge, and then he stumbles, slides on for 0.3 s and comes down from a leap (`_halt`, `skid`). `test/runners_test.dart` plays it with all of them.
- A small clock beside the button of the strike says when his falcon, his net or his dog comes again (`HelperClock`). It is no button: the animal comes by itself, and a run has
  one button. It stands low on the sand, where it hides nobody.
- Enemies he has not met yet are all black, and their name is «؟», on the map and in the book (`FoePic.secret`).
- Adding a friend is one amber button with the same words everywhere, «أضف صديقًا» (`AddFriend`): in «ربعي», in the lists and on the page of the leaders. One tap makes his first
  list by itself (`Online.make`, "Team Aziz") and opens the sheet of the phone with his link; only his name is asked when it is missing. The CEO had not found it.
- A shot hits whatever is seen of an enemy, up to the right edge, and flies on until it is out of sight (`shotTail`). In duels and on the friends'
  road the old rule stays (12 points inside), so old links stay good.
- Weapon, white dots and shot lie on one line at every moment, with every hero and weapon: `HeroPainter.turn` and `_key` put all hands on the line of
  the shot, all barrels end at the same height, and only the kick of a gun lifts it a little (`test/motion_test.dart`).
- Every outfit has a name after its colours (`S.outfitName`, the CEO, 29 December 2026: never "outfit 1, outfit 2"). A new outfit gets one too. That outfits do not change the power stands as a
  note below them in the shop.
- Outfits are painted by exact areas (`tool/art/heroes.js`), so that no colour runs onto hands, belts and coats. The band on a ghutra (agal) has
  an area of its own and keeps its colour.
- Two powers that go together (`Combo` in `balance.dart`): both from the first step are enough. The card shows it before he chooses
  (gold plate with the other power), a banner says it once, and the pause screen keeps the pairs. A pair makes a run 4 to 18% longer, a card for the animal about as much as Weak Spot or Thorn Tips.
  Never in a duel. No card is offered that would do nothing (Quick Hands at the highest speed of the weapon).
- The three power cards take the finger themselves (`_Cards` in `run_screen.dart`), not through a tap
  recognizer: that one drops a tap whose finger moved 18 points, which a thumb in a hurry does. A
  touch counts when it begins 0.3 s after the cards came and slides less than 48 points.
- The screen of a run is drawn again only when a number in `_refreshHud` (`run_game.dart`) changes. Whatever a player can change there has to be in it: with six
  pieces of a set two choices of powers come right after each other, and the second cards stayed away until he paused (30 December 2026, `Sim.picked`).
- No power cards when the round is over (`Sim.roundOver`): the road of a level is walked and nobody is
  left on it.
- The pause screen shows the powers he chose in this run; a tap says what one does (`_Chosen` in `run_screen.dart`).
- `game.calm` follows the phone's "reduce motion" setting: no shaking, zoom or slow motion.
- Pictures of gear, materials and jumping animals were made with ChatGPT, on a green screen, and are
  in `art/raw/gear` and `art/raw/foes`. Every animal wears a brown leather mask with gold studs.
- The green-screen sheets for heroes, foes and the mountain world are in `art/raw/heroes`,
  `art/raw/foes` and `art/raw/mountain`. `tool/art/heroes.js` cuts the heroes and paints
  outfits.
- Only the pictures of the chosen hero are loaded for a run (`Art.fight`). The scenery of worlds 4 to 7 (`Art.world`)
  is loaded when he goes there, and on the Endless Road one world ahead. Take a painting of a world from
  `Art.painting`, never by name: it may not be there yet.
- Duels and the friends' road of the day stay in the first three worlds with the first eight weapons (`duelWorlds`,
  `duelArms`), so old links and the trainers stay good.
- An enemy that comes out of another one (`leaves`) takes its numbers from `hitRng` and stands on the page of the big
  one in the book.
- The Arab Future is Arab first and future second: wind towers, mashrabiya, an aqueduct, dhows that fly, Sadu
  patterns made of light. No generic science fiction. Its enemies are machines that nobody steers any more, so they
  break into bronze and light (`EnemyDef.machine`), never into feathers. Animals wear their masks here too.
- An image of light (`Enemy.of`, the gazelle's) never counts: no gold, points, streak or danger, and it is gone
  before it could touch him. The real one has a shadow.
- Every world begins its background painting at the start (`Scenery.from`). Further on the painting is mirrored, and
  there were two suns in the sky.
- The sound effects are real free recordings, cut and mixed by `tool/sfx/real.js` (needs ffmpeg): the packs of Kenney, and a real bow,
  gun, dog and falcon in `tool/sfx/free`. Every source is in `assets/sfx/CREDITS.md`. Only 7 (wind, sand, the long thuds and the signs
  of a win or a loss) are still made by `tool/sfx/make.js`. The falcon and the dog are heard at most every 6 seconds. Loudness is set for a phone speaker: only what is above about
  300 Hz counts, and a dull thud gets its bright part lifted.
- In a browser the pictures load 12 at a time and each is asked for three times: on a weak
  connection requests get lost when hundreds start together. When one still fails, the loading
  screen says so and offers "Try again". The bar never stands still for ever.
- `web/index.html` draws the loading screen (logo and bar) before the game has started, in the
  same place as `_Loading` in `lib/main.dart`. The first screen of the iPhone (`LaunchScreen.storyboard`) shows the same logo there too.
  Change all three together.
- The win picture replaces the archer in one frame, at the lowest point of a small knee bend,
  as he leaves the ground. A blend showed him with two bows.
- The dots of the road on the level map leave out the place of the stars under a level.
- In a browser the picture has at most 1.6 million pixels on a phone and 2 million on a computer
  (`web/index.html`). There the time for a frame grows with the pixels: on an M1 Mac 9 ms for
  1.3 million, 15 ms for 2.8 and 35 ms for 4.7, which is half the speed. The app keeps the
  phone's full resolution.
