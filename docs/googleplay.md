# Google Play

How the Android version is built and what Google asks for. The account, tester addresses, keys and
passwords are never written here: this repo is public.

## Three doors

| Track | Who gets it | What Google wants first |
|---|---|---|
| Internal testing | up to 100 people whose Gmail address is on the list | only the app entry and the file; it is there within about an hour |
| Closed testing | testers on a list | store page, privacy page, all questions under "App content", then a review |
| Production | everybody | the account is a personal one: at least 12 testers in a closed test for 14 days without a break, then "Apply for production" |

Testers in the internal test do not count for the 14 days.

The internal test is open since 27 December 2026 (build 14, then 15). Until Google has reviewed the app, testers see its package name in place of رمال.
The link for joining stands under Internal testing → Testers; it works only for the Gmail addresses on the chosen list.

## Sending a new build

1. Raise the build number in `pubspec.yaml`. Google takes each number once, as Apple does.
2. `android/key.properties` points to the upload key outside the repo (`storeFile`, `storePassword`,
   `keyAlias`, `keyPassword`). Git ignores it. Without it the build is signed with the debug key, and Google
   refuses that.
3. `flutter build appbundle --release --dart-define=API=https://rimal-lists.rimal2.workers.dev
   --dart-define=ROOMS=wss://rimal-rooms.rimal2.workers.dev`, with the login also `--dart-define=GOOGLE_WEB=…` (`online.md`)
4. The file is `build/app/outputs/bundle/release/app-release.aab`.

On a computer set to Arabic, Java writes `classes٢.dex` with an Arabic digit and the bundle breaks.
`org.gradle.jvmargs` in `android/gradle.properties` keeps it in English. For `bundletool` and `sdkmanager` set
`JAVA_TOOL_OPTIONS="-Duser.language=en -Duser.country=US"`.

## Texts

- Name: رمال (Arabic), Rimal (English). A game, free, no ads, no purchases.
- Texts, pictures and the wide banner: `stores.md`.
- Data safety: the lists are optional. Only a player who makes or joins a group, or chooses a country for the lists of
  countries and world, sends his chosen nickname, his character and picture, his scores and stars, and the country he chose
  himself to our own server. Name, picture, stars and country are then seen by other players. It goes over https, is given to
  nobody else, and "Delete my data from the lists" in the game removes it. No email, contacts, location, advertising ID or tracking:
  the country is a choice, never read from the phone.
- The login adds: a user ID (a SHA-256 of the number Google or Apple gives this game) and the saved progress, both only for a
  player who signs in. Google also wants the address of a page where he can ask for deletion: `privacy.html`, with its part
  about deleting.
- What the form says exactly stands under "What is filled in" below.
- Users interact: yes, they see names other players chose. There is a word filter and a way to report a name. No chat: two
  friends on one road have four fixed signs. The phones in a room (four at most) get the nickname, the hero and the picture, and the room forgets them after about three hours.
- Permissions: only the internet. `AndroidManifest.xml` takes out the two for fingerprints that Google's login library brings along.

## What is filled in (28 December 2026)

All setup forms are done; the owner said yes to the last ones on 28 December 2026. The same day everything went to Google for its first review,
together with build 16 in the closed test (18 changes). **Google agreed on the same day, and the closed test has been open since 28 December 2026.** What stands under
"Publishing overview → Changes in review" is what a reviewer sees. "Managed publishing" is off: once Google agrees, the closed test opens by itself, for the people on the list only.
The button for sending stays locked until a release with a file lies in the closed test.

| Form | Answer |
|---|---|
| Privacy policy | `https://v7s7.github.io/remal/privacy.html` |
| Ads, Advertising ID, Government apps | no |
| Financial features, Health | none |
| Sign in details | everything can be used without an account |
| Target audience | 13 to 15, 16 to 17, 18 and older (Google does not offer less than 13 here) |
| Category | Game, Action |
| Contact details (public) | the mail group of the game and `help.html`, no phone number |
| Trader status | yes, as the account |
| Store page | Arabic (default, «رمال») and English (United States, Rimal): texts, icon, banner, six pictures, the same six for both sizes of tablets. All of them are labelled as made with AI: the paintings come from ChatGPT and Gemini |
| Age rating (IARC) | see below |

Data safety: all of it collected, nothing shared, encrypted on the way, account by OAuth, deletion at `privacy.html#delete`.

| Data | Optional | Purpose |
|---|---|---|
| Name (the nickname) | yes | app functionality |
| Email address: it stands in Google's or Apple's ticket at the login, is read past and never stored ("processed ephemerally") | yes | account management |
| User IDs | yes | app functionality, account management |
| Other info (the country he chose) | yes | app functionality |
| App interactions (how many phones opened the game, as totals) | no | analytics |
| Other user-generated content (the name of a group) | yes | app functionality |
| Other actions (scores and progress) | yes | app functionality |

**Age rating.** A game. Violence yes, against people and creatures: a made-up world, no blood, no war, reactions that are not real, often seen from
far away, frightening figures and real animals. Fear, sexuality, gambling, language, drugs, crude humour, digital purchases: no. Players meet others: yes,
they see names and four fixed signs, can block and report, can keep to friends, and there is no chat. The result: 12 in Saudi Arabia, 10+ in North America
and Brazil, 12+ in South Korea, 15+ in Indonesia, with the sign "Users Interact". When a chat, purchases or anything drawn by chance come, answer it again.

## The closed test

- Track "Alpha", all 178 countries (only people on the list can join, so their country never stands in the way), feedback to the mail group.
- Testers: the list "Rimal testers", which belongs to this game only, and "Internal testers" (25 people), which belongs to another app of the owner too.
  He allowed both for both tests (28 December 2026). New people for this game go into "Rimal testers", never into the other one.
- While a review runs, every further change that is sent begins it again from the start. So nothing is sent before Google has answered.
- Whoever has joined the internal test has to leave it (the same link) before he joins the closed one, or Google does not count him.
- The link for joining stands under Closed testing → Alpha → Testers ("Join on the web"). For an address that is on no list it says "App not available".
- The 14 days begin when 12 people have joined. It is better to have 15 to 20, because some leave. How many there are stands on the dashboard of the
  app, under "Production" (0 on 28 December 2026, in the evening).

Tips for the console: pictures land in the list in the order in which they arrive. To sort them, take them off, mark them in the library in the right
order and press the paper clip. "Send app for review" stands only on the page "Publishing overview". Many pages ask a second time after "Save": without
that answer nothing is saved. "Save as draft" of a release works only when the file is in it. The file of a build is dragged into the page by hand.

## With build 17

Sent for the closed test on 28 December 2026, in the evening (one change, "Changes in review"). Testers keep build 16 until Google agrees, then 17 comes as an update.

The apps have the rules of the web page again (`teamRules` 3), so a phone and a browser can meet in a live room. Tried on 28 December 2026: ten team runs and six
live duels, played once as an app and once in the browser, had the same checksum at every point. Phones with build 16 meet only each other.

The words for "Release notes" (at most 500 letters for each language):

- ar: جديد: العب مباشرة مع صديقك في غرفة واحدة، فريق واحد أو 1 ضد 1، ومعها ذهب لأول ثلاث ألعاب كل يوم. قافلة تجمع لك الذهب وأنت بعيد، وصندوق اليوم، وسلسلة الفوز. وحركة القوس والأسهم صارت أجمل.
- en-US: New: play live with a friend in one room, as a team or 1 against 1, with gold for the first three games a day. A caravan gathers gold while you are away, and there is a chest of the day and a win streak. Bow and arrows move better.

## With build 18

The file was built on 29 December 2026. Its rules for live rooms are new (`teamRules` 4): it meets only build 18 on the iPhone and the web page of the same day, not build 17.
On that day build 17 was already open for the testers (since 28 December, 22:26), and 5 of the 12 had joined.
Sent for the closed test the same evening (one change, "Changes in review"). Google published it on 30 December 2026. A draft release stays there when the page is closed:
"Edit release" on the track opens it again.

The words for "Release notes" (at most 500 letters for each language):

- ar: جديد: ثلاث نجوم أسهل في المراحل الأولى، وصفحة أجمل في نهاية كل مرحلة. الأعداء بأوزان مختلفة ولا يرجعون بلا نهاية. تصوّب إلى تحت أكثر. فكّك عتادك واسترجع ذهبك. واللعبة تملأ شاشة الجوال القابل للطي. للعب مع صديقك، حدّثا اللعبة معًا.
- en-US: New: three stars are easier in the first levels, and a nicer page ends every level. Enemies have different weights and are no longer pushed back without end. Aim further down. Take gear apart and get your gold back. The game fills phones that fold. To play with a friend, both of you need this version.

## With build 21

Sent to Google's review in the closed test on 31 December 2026.

It brings the testers everything of builds 19 to 21, which Google never had. The rules for live rooms are those of build 18 (`teamRules` 4), so it meets 18 to 20 too.

The words for "Release notes" (at most 500 letters for each language):

- ar: جديد: كل عدو له شكل خاص به. السهم ينزل بحركة صغيرة من إصبعك، فتصيب القريب منك. صفحة «المدربون» تريك كيف تغلب كل مدرب. كل جائزة مقفلة تأخذك إلى مكانها. وتقدر تحفظ تقدمك بعد المرحلة الثالثة. وأصلحنا تعليق اللعبة بعد اختيار القوة الأولى.
- en-US: New: every enemy has a look of his own. A small slide of the finger brings the arrow down to an enemy right in front of you. The "Trainers" page shows how to beat each trainer. Every locked prize takes you to where you earn it. Save your progress after the third level. Fixed: the game could hang after choosing the first power.

## With build 24

The file was built on 1 January 2027. It is not at Google yet: the owner drags it into Google's page himself. Build 23 was never sent.

It brings the testers everything of builds 22 to 24. The rules for live rooms are those of build 23 (`teamRules` 7), so it meets 23 and 24 on the iPhone and the web page, not build 21.

The words for "Release notes" (at most 500 letters for each language):

- ar: جديد: «أطول طريق» في المتصدرين: من وصل أبعد من ربعك ودولتك والعالم؟ العبوا ثلاثة أو أربعة في غرفة واحدة، كل واحد لنفسه أو 2 ضد 2. طلقاتك ذهبية وطلقات صديقك فيروزية. «أضف صديقًا» من داخل الغرفة. اختاروا السلاح والمدة في اللعب ضد بعض. زر «اخلط» يعطيك بطاقات قوى غيرها. وكل طلقة تصيب الرأس تُحسب. الشاشة الرئيسية أبسط. مهم: حدّثوا كلكم لتلتقوا في غرفة واحدة.
- en-US: New: "Longest road" in the leaders: who came furthest? Three or four friends in one room, each for himself or 2 against 2. Your shots are golden, your friend's are teal. Add a friend right in the room. Choose the weapon and the time when you play against each other. "Shuffle" brings other power cards. Every shot that hits a head counts. A simpler home screen. Important: all of you need this update to meet in a room.
