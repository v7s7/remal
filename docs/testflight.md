# TestFlight texts

For the "Test Information" page in App Store Connect. Contact details are typed in there by the
owner and never written here: this repo is public.

## Beta App Description

**Arabic**

رمال 2 لعبة رماية بإصبع واحد. تمشي مع رامٍ في الصحراء، وتحرّك إصبعك لتصوّب. فيها 70 مرحلة في سبعة
عوالم، وعتاد تجمعه وتطوّره، وطريق بلا نهاية، وتحدٍّ يومي. تعمل بدون إنترنت، ولا إعلانات فيها ولا شراء.

**English**

Rimal 2 is a one-finger archery game. You walk through the desert with an archer and slide your
finger to aim. It has 70 levels in seven worlds, gear to collect and improve, an endless road and a
daily challenge. It works offline and has no ads and no purchases.

## What to Test

**Arabic**

- صفحة المتصدرين: اختر دولتك وشاهد مكانك في دولتك وفي العالم. هل رقم نجومك صحيح؟
- اعمل مجموعة مع ربعك وأرسل لهم الرابط. هل ظهرت نقاطهم عندك؟
- كلب الصياد يمشي معه دائمًا ويهجم وحده. درّبه أو درّب الصقر أو الشبكة من صفحة الأبطال. هل تلاحظ الفرق؟
- في العوالم 4 إلى 7: هل شكل كل عدو يناسب ما يفعله؟ الدرع المكسور يبقى مكسورًا، والحجر المرمي بحجم الحجر الذي في اليد.
- سجّل الدخول من صفحة ملفك، ثم افتح اللعبة على جهاز آخر. هل رجع تقدمك؟
- هل المراحل سهلة أم مناسبة أم صعبة؟
- هل تتوقف اللعبة أو تتقطع، خصوصًا حين يكثر الأعداء؟
- هل بقي تقدمك من النسخة السابقة كما هو؟
- إذا رأيت خطأ، خذ لقطة شاشة وأرسلها من TestFlight.

**English**

- Leaders: choose your country and look at your place there and in the world. Is the number of your stars right?
- Make a group with your friends and send them the link. Do you see their points?
- The hunter's dog always walks with him and attacks by itself. Train the dog, the falcon or the net on the heroes page.
  Do you feel the difference?
- Worlds 4 to 7: does every enemy look like what it does? A broken shield stays broken, and a stone in the air is as big
  as the one in the hand.
- Sign in on your profile page, then open the game on another device. Is your progress there?
- Are the levels easy, good or hard?
- Does the game stop or stutter, especially with many enemies?
- Is your progress from the last build still there?
- If something looks wrong, take a screenshot and send it from TestFlight.

## Beta App Review

- Sign-in required: no.
- Notes: The game needs no sign-in, has no ads and no purchases, and works offline. Progress is saved on
  the phone. The lists are optional: only when a player makes or joins a group of friends, or chooses a country for the
  lists by country ("Leaders" on the home screen), does the game send his chosen nickname, his character and his scores to our own
  small server. Names go through a word filter, and any name can be reported in the game; three reports hide it. There is no chat. Signing in with Apple or
  Google is optional too (tap the picture on the home screen, then "Save my progress"): it only keeps a copy of his progress,
  and we store no email and no real name. "Delete my account and data" on the same page removes all of it from our
  server. No contacts, location or tracking. Level 1 starts with the Play button.
- Encryption: none (`ITSAppUsesNonExemptEncryption` is false).

## Sending a new build (Mac only)

The app is in App Store Connect as «رمال 2» (`com.rimal.rimal2`), since 25 December 2026.

1. Raise the build number in `pubspec.yaml` (`8.0.0+8` was the first one, `8.0.0+9` has seven worlds and the
   friends' lists, `8.0.0+10` the login, `8.0.0+11` the new pages, stronger guns, powers for the animals and real sounds,
   `8.0.0+12` real steps and falls, the weapons page and the pictures for the profile). Apple takes each number once.
2. `flutter build ipa --release --no-codesign --dart-define=API=https://rimal-lists.rimal2.workers.dev`,
   with the login also `--dart-define=APPLE_LOGIN=true` and the two ids of Google (all in `online.md`)
3. Give the archive the permission for Apple's login. It was built without a signature and has lost it, and then the login
   fails on every phone: `codesign -f -s - --entitlements ios/Runner/Runner.entitlements
   build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app`. Check the finished app with
   `codesign -d --entitlements - Payload/Runner.app`: it must name `com.apple.developer.applesignin`.
4. `xcodebuild -exportArchive` with an options file outside the repo: method `app-store-connect`, manual
   signing, certificate `Apple Distribution`, profile `Rimal2 AppStore Login` (the one
   without "Login" is no longer valid). Automatic signing fails: the
   owner's key has no right to it. The profile ends on 1 March 2027, together with the certificate.
5. `xcrun altool --upload-app` with the key in the owner's shell. Keys and the team ID stay out of the repo.
6. The first build of every new version waits for Apple's beta review before the public link gives it out.
   Only one build of a version can be in that review. A newer one is refused until the first is done or expired. The review
   notes and the description belong to the app, not to a build: change them in the moment the new build is sent.
