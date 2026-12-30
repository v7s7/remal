# رمال / Rimal

A desert archery game for phones and tablets, in Arabic and English, made with
[Flutter](https://flutter.dev) 3.50.4 and [Flame](https://flame-engine.org).

Slide a finger up or down to aim. The archer walks and shoots by himself. Headshots
do double damage. Seven worlds with seventy levels (Desert Raids, The Pearl Coast, Sarawat Heights,
Empty Quarter Nights, The Rains of Dhofar, The Black Harrat, The Arab Future), an Endless Road, a Daily
Challenge, seven heroes with three outfits each, and thirteen weapons.

## Run it

Install Flutter **3.50.4** once. If your other projects need a different version, unzip this
one into its own folder and call its `bin/flutter` directly.

```
flutter pub get
flutter run
```

- **iPhone or iPad:** needs the Mac with Xcode. Open `ios/Runner.xcworkspace` once, choose
  your team under Signing & Capabilities, then `flutter run`.
- **Android:** needs Android Studio, and a phone with USB debugging or an emulator. The first
  build downloads Android build tools (NDK 28.2 and Build-Tools 36), so it takes a while.
- **Browser:** `flutter run -d chrome`

## Test it

```
flutter analyze
flutter test
```

- `flutter test tool/shots.dart --dart-define=SET=run` saves pictures of the real game in
  `renders/shots`. The sets are `home`, `run`, `road`, `daily`, `end`, `sizes`, `heroes` and
  `motion`.
- `dart run tool/balance.dart 0` lets bots play many runs of world 1 and prints how far they
  get. Other choices: `1`, `2`, `weapons`, `heroes`, `road`, `daily`. Use it after changing any
  number in `lib/core/balance.dart`.

## Two computers

1. Before you start: `git pull`
2. When you finish: a branch of its own, a commit, `git push`, and a pull request into `main`

New here? Begin with [docs/handover.md](docs/handover.md) (Arabic and English).

## Before the app stores

- The app ID is `com.rimal.rimal2`, from when the game was called Rimal 2. Nobody sees it, and it stays: another ID would be another app.
- Android has its own upload key, outside this repo. Never commit it.
- "Dev mode" in the settings is only in builds for testing at home (`devTools`), never in a release.
- What is still open stands in [docs/stores.md](docs/stores.md) and [docs/handover.md](docs/handover.md).
