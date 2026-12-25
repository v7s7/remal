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

## Sending a new build

1. Raise the build number in `pubspec.yaml`. Google takes each number once, as Apple does.
2. `android/key.properties` points to the upload key outside the repo (`storeFile`, `storePassword`,
   `keyAlias`, `keyPassword`). Git ignores it. Without it the build is signed with the debug key, and Google
   refuses that.
3. `flutter build appbundle --release --dart-define=API=https://rimal-lists.rimal2.workers.dev`, with the login also
   `--dart-define=GOOGLE_WEB=…` (`online.md`)
4. The file is `build/app/outputs/bundle/release/app-release.aab`.

On a computer set to Arabic, Java writes `classes٢.dex` with an Arabic digit and the bundle breaks.
`org.gradle.jvmargs` in `android/gradle.properties` keeps it in English. For `bundletool` and `sdkmanager` set
`JAVA_TOOL_OPTIONS="-Duser.language=en -Duser.country=US"`.

## Texts

- Name: رمال 2 (Arabic), Rimal 2 (English). A game, free, no ads, no purchases.
- Description: the beta description in `testflight.md`.
- Data safety: the friends' lists are optional. Only a player who makes or joins a group sends his chosen
  nickname, his character and his scores to our own server. It goes over https, is given to nobody, and "Delete my
  data from the lists" in the game removes it. No email, contacts, location, advertising ID or tracking.
- When the login is switched on (`online.md`), add: a user ID (a SHA-256 of the number Google or Apple gives this game) and the saved
  progress, both only for a player who signs in. Google then also wants the address of a page where he can ask for deletion.
- Permissions: only the internet. `AndroidManifest.xml` takes out the two for fingerprints that Google's login library brings along.
