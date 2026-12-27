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
  friends on one road have four fixed signs. The friend's phone gets the nickname, the hero and the picture, and the room forgets them after about three hours.
- Permissions: only the internet. `AndroidManifest.xml` takes out the two for fingerprints that Google's login library brings along.

## What is filled in (27 December 2026)

Everything below is saved in the console and waits under "Publishing overview → Changes not yet submitted for review". Nothing was sent. The
dashboard counts 8 of 12 tasks, and Google unlocks "Send for review" and the closed test only when all of them are done.

| Form | Answer |
|---|---|
| Privacy policy | `https://v7s7.github.io/remal/privacy.html` |
| Ads, Advertising ID, Government apps | no |
| Financial features, Health | none |
| Sign in details | everything can be used without an account |
| Target audience | 13 to 15, 16 to 17, 18 and older (Google does not offer less than 13 here) |
| Category | Game, Action |
| Store page | Arabic (default) and English (United States): texts, icon, banner, six pictures, the same six for both sizes of tablets; a draft |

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

Open, because only the owner can say it:

1. **Age rating**: page 1 asks him to accept the terms of the rating office (IARC) and for an email address. Planned answers: a game; mild
   cartoon violence with bows and old guns, no blood; no gambling and no loot boxes; no chat, but players see nicknames (filtered, can be reported).
2. **Trader status** for this app. The account is declared as a trader, and Google has "Yes" chosen already.
3. **Contact details** (the mail group of the game, the help page): the button there is "Save and publish", so it goes out at once.
4. **Pictures made with AI**: the last step of the store page asks whether the pictures are labelled so. Labelled ones get a sign in the store.
   The paintings of the game were made with ChatGPT and Gemini.
5. The Arabic name in the console is still «رمال 2», the English one is Rimal.

Then: a closed test with build 16 or later, at least 12 people with Android phones who join and stay for 14 days.

Tips for the console: pictures land in the list in the order in which they arrive. To sort them, take them off, mark them in the library in the right
order and press the paper clip. "Send app for review" stands only on the page "Publishing overview".
