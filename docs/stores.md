# The stores: texts, pictures, and what is still open

Both stores ask for the same things in other words. Google's own questions are in `googleplay.md`, sending a build in
`testflight.md`. **Nothing here goes to a store before the owner says yes.** Contact details, team ID and keys are never written here.

## Pictures

`flutter test tool/store.dart` makes them all from the real game, in Arabic and English, into `renders/store` (not in Git):

| Files | For |
|---|---|
| `iphone_1` to `iphone_6`, 2868×1320 | App Store, 6.9 inch iPhone. Apple makes the smaller ones itself |
| `ipad_1` to `ipad_6`, 2752×2064 | App Store, 13 inch iPad (asked for, because the game runs on iPad) |
| `play_1` to `play_6`, 1920×1080 | Google Play, phone and tablets |
| `play_banner`, 1024×500 | Google Play, the wide picture |
| `web/icons/Icon-512.png` | Google Play, the icon |

After a change of a screen: make them again, before a new version is sent. The numbers in the lines come from the game.

## The name

The owner named the game **رمال / Rimal** on 27 December 2026, without the 2. The apps say so from the next build on (after 14).

- Google Play says رمال / Rimal since 28 December 2026. Still «رمال 2» until the owner says yes: App Store Connect and the window of the Google login.
- Apple allows every name once. "Rimal" alone is already a lifestyle app of somebody else, and there are games called "Rimal: Desert Blocks" and
  "Rimal: Rise Of Lost Land". So the store name probably needs a second part. Under the icon it says only رمال or Rimal.

## App Store texts

| | Arabic | English | At most |
|---|---|---|---|
| Name | رمال | Rimal | 30 |
| Subtitle | رماية بإصبع واحد في الصحراء | One-finger desert archery | 30 |

**Promotional text** (170, can be changed without a new version)

> 7 عوالم و70 مرحلة، وأبطال معهم صقر وسلوقي وشبكة. تحدٍّ جديد كل يوم، وقوائم لربعك ولبلدك. بلا إعلانات، وتلعب بدون إنترنت.

> 7 worlds, 70 levels, and heroes with a falcon, a Saluki and a net. A new challenge every day, and lists for your friends and your country. No ads, plays offline.

**Keywords** (100)

    رماية,قوس,سهم,صحراء,صقر,بادية,عربية,بحرين,سعودية,خليج,تصويب,مغامرة,تحدي,اوفلاين,بدون نت,فارس,صياد
    archery,bow,arrow,desert,falcon,arab,archer,aim,offline,saudi,gulf,adventure,hunter,boss,saluki

**Google's short text** (80)

> صوّب بإصبع واحد واعبر 7 عوالم من الصحراء إلى المستقبل. بلا إعلانات.

> Aim with one finger across 7 worlds, from the desert to the future. No ads.

**Description** (4000, for both stores)

```
رامٍ واحد، وإصبع واحد، وصحراء مليانة أعداء.

حرّك إصبعك لتصوّب، والبطل يمشي ويرمي وحده. إصابة الرأس ضررها أكبر، وكل عدو له طريقته: من يقفز، ومن يحتمي بدرعه، ومن يطير فوقك.

• 7 عوالم و70 مرحلة: من غارات الصحراء وساحل اللؤلؤ إلى مستقبل عربي فيه بيوت الريح والسفن الطائرة.
• 7 زعماء، أولهم عملاق الرمال.
• 7 أبطال: الصقّار ومعه صقره، والصيّاد ومعه كلبه السلوقي، والنوخذة ومعه شبكته. درّبهم ليصيروا أقوى.
• 13 سلاحًا بين قوس وبندقية، لكل سلاح ضرره وسرعته بأرقام واضحة.
• 42 قطعة عتاد تكسبها من المراحل وتطوّرها.
• لكل بطل ضربة كبرى حين يمتلئ زرّها: مطر سهام، أو ثلاثة صقور، أو شبكة كبيرة.
• طريق بلا نهاية، وتحدٍّ يومي متساوٍ للجميع.
• «مع بعض»: أنت وصديقك على طريق واحد في الوقت نفسه، أو حتى 4 لاعبين ضد بعض، أو 2 ضد 2.
• تحدّ ربعك برابط، وقوائم لأصدقائك ولبلدك وللعالم.

بلا إعلانات، وبلا صناديق مجهولة: ترى كل شيء وثمنه بالذهب قبل أن تأخذه. تلعب بدون إنترنت، وتسجيل الدخول اختياري ليحفظ تقدمك.
```

```
One archer, one finger, and a desert full of enemies.

Slide your finger to aim; the hero walks and shoots by himself. Headshots hurt more, and every enemy is different: some jump, some hide behind a shield, some fly over your head.

• 7 worlds and 70 levels: from desert raids and the Pearl Coast to an Arab future with wind towers and flying dhows.
• 7 bosses, beginning with the Sand Golem.
• 7 heroes: the Falconer with his falcon, the Hunter with his Saluki, the Nokhatha with his net. Train them to make them stronger.
• 13 weapons, bows and guns, each with its damage and speed in clear numbers.
• 42 pieces of gear that you earn in levels and improve.
• A big strike for every hero when its button is full: a rain of arrows, three falcons, a great net.
• An endless road, and a daily challenge that is equal for everybody.
• Together: you and a friend on one road at the same time, up to 4 players against each other, or 2 against 2.
• Challenge a friend with a link, and see lists for your friends, your country and the world.

No ads and no loot boxes: you see everything and its price in gold before you take it. Plays offline, and signing in is optional and only saves your progress.
```

## Answers

- Category: Games → Action, second Adventure. Price: free. No ads. No purchases (change this the day that changes).
- Age: cartoon or fantasy violence, mild; bows and old guns are shown; no blood. No gambling, no loot boxes, no contests, no web access, no
  chat. Players see nicknames others chose: filtered, and any can be reported.
- Privacy page: `privacy.html`. Terms of use: `terms.html` (online since 31 December 2026; what the law of Bahrain asks for stands in
  `handover.md`). Help page (Apple calls it Support URL): `help.html`. Both beside the page for testers,
  online since 26 December 2026.
- Apple's privacy questions, the same as in `ios/Runner/PrivacyInfo.xcprivacy`: User ID, Gameplay Content and Other User Content (the
  nickname), linked to the player, only for the function of the app, never for tracking. Since build 14 also Product Interaction, not
  linked to anybody, for analytics: how many phones opened the game on a day. Google asks the same under "App activity".
- Encryption: only https (`ITSAppUsesNonExemptEncryption` is false). Rights: all art and sounds are our own or free to use (`assets/sfx/CREDITS.md`).

## Before the release

| What | Who |
|---|---|
| Play the last build on a real iPhone from start to end; also an old one and an Android phone | owner and testers |
| Try the login: save, delete the game, install it again, come back; then delete an account for real | owner |
| Decide about purchases: in the first version or later | owner |
| Exchange `gameLink` in `lib/app/share.dart` for the link of the store | Claude, when the app has its page |
| Google: 12 testers in a closed test for 14 days without a break. This takes longest, so begin with it | owner invites them |
| Google Cloud: "Verify branding" for the login window (name and logo) | owner |
| Apple: fill the page with the texts and pictures above, choose the build, send it for review | Claude fills, owner says yes |
