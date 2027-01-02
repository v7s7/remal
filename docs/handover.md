# تسليم المشروع / Handover

آخر تحديث: 31 ديسمبر 2026. من هذا اليوم يدير «الرئيس التنفيذي» (CEO) اللعبة، بقرار من صاحبها.

> **انتبه: هذا المستودع عام، ويقدر أي شخص في العالم يقرأه.** لا تحط فيه كلمات سر ولا مفاتيح ولا إيميلات ولا بيانات لاعبين.
> ولا تحوّله إلى خاص: في الحساب المجاني تختفي معه نسخة المتصفح وصفحة الخصوصية التي يطلبها المتجران.

## ابدأ من هنا

1. اقبل دعوة GitHub، ثم حمّل المشروع: `git clone https://github.com/v7s7/remal.git`
2. ثبّت Flutter **3.50.4** بالضبط. الآيفون يحتاج جهاز Mac فيه Xcode. الأندرويد والمتصفح يعملان على ويندوز أيضًا.
3. افتح المجلد في Claude Code واكتب له: «اقرأ `CLAUDE.md` و`docs/handover.md`، وقل لي وين وصلنا».
   كل قواعد اللعبة وقراراتها مكتوبة في `CLAUDE.md`، وClaude يقرؤها وحده.
4. جرّب: `flutter pub get` ثم `flutter run -d chrome`.
5. قبل كل شغل: `git pull`. بعده: فرع جديد، ثم Pull Request إلى `main`. ولا يشتغل اثنان على نفس الشيء في نفس الوقت.

## وين وصلنا

| المكان | النسخة الآن |
|---|---|
| `main` | النسخة 24 (1 يناير 2027): أرقام التطوير في الشاشة الرئيسية مخفية وتُفتح من الإعدادات، وسرعة الرمي دائمًا برقمين بعد الفاصلة، وقائمة «أطول طريق» في المتصدرين، والكل يمشي للأمام، والصوت يطلع في وقته على الجوال، وميداليات المراحل الصعبة في الملف. 24 تلتقي مع 23 في غرفة واحدة. والذي في 23: طلقات الصديق بلون مختلف، ولا سلو موشن بسبب جوال بطيء، و«أضف صديقًا» داخل الغرفة، واختيار السلاح والوقت (1:30 أو 2:00 أو 3:00) في اللعب ضد بعض. من عنده 22 أو 21 لا يلتقي مع 23 في غرفة واحدة، فليحدّث الكل. والذي جاء في 22: غرفة لأربعة (كل واحد لنفسه من 2 إلى 4، أو 2 ضد 2 ومهارات الشريكين مشتركة)، وزر «اخلط» للبطاقات، وتأخير أقل، وكل طلقة تصيب الرأس تُحسب (`four-friends.md`) |
| `main`، بعد النسخة 24 | رأس كل عدو يُحسب الآن في مكانه المرسوم بالضبط، حتى وهو يقفز أو ينقضّ أو يهجم (ملاحظة صاحب اللعبة، 1 يناير 2027). لم تخرج في نسخة بعد. من يلعب بها أونلاين يحتاج أن يكون عند صديقه نفس النسخة |
| TestFlight، الفريق | 24 (1 يناير 2027) |
| TestFlight، الرابط العام | 21. النسخة 24 تنتظر موافقة صاحب اللعبة |
| Google Play، الاختبار المغلق | 21 (نُشرت للمختبرين في 31 ديسمبر 2026، 11:34). من عنده نسخة أقدم من 20 يحدّث من Google Play: فيها خطأ يعلّق اللعبة بعد اختيار القوة الأولى لمن يلبس 6 قطع من طقم واحد. النسخة 24 مبنية وموقّعة منذ 1 يناير 2027 ولم تُرفع بعد: يسحبها صاحب اللعبة بنفسه إلى صفحة Google، وقبلها يسمع أحد الصوت على جوال Android (المشغّل جديد ولم يُجرّب هناك). (22 و23 لن تُرفعا). من عنده 21 ومن عنده 23 لا يلتقيان في غرفة واحدة |
| صفحة المتصفح | 24 (1 يناير 2027) |
| الخادم | القوائم والغرف: أحدث نسخة (القوائم منذ 1 يناير 2027 مع «أطول طريق»). الغرف لأربعة لاعبين منذ 31 ديسمبر 2026، ومن عنده 21 يبقى يلعب مع غيره من 21 |
| صفحة الخصوصية وشروط الاستخدام الجديدة | منشورتان منذ 31 ديسمبر 2026: `privacy.html` و`terms.html` في عنوان صفحة المتصفح |

## الحسابات التي تحتاجها

يعطيك إياها صاحب اللعبة بدعوة من داخل كل خدمة. لا ترسلا كلمة سر في واتساب.

| الخدمة | لماذا | كيف |
|---|---|---|
| GitHub | الكود وصفحة المتصفح | Settings ← Collaborators |
| App Store Connect | TestFlight ومتجر Apple | Users and Access، دور Admin |
| Google Play Console | الأندرويد | Users and permissions |
| Google Cloud، مشروع `rimal-2` | الدخول بحساب Google | IAM |
| Cloudflare (حساب للعبة وحدها) | الخادم وقاعدة البيانات | Members |
| مجموعة Google للعبة | رسائل اللاعبين | أضفه مديرًا |

## أشياء ليست هنا، وتُسلَّم باليد

على جهاز صاحب اللعبة فقط. الأفضل نسخها على USB، لا بالواتساب ولا بالإيميل:

1. **مفتاح رفع الأندرويد** وكلمة سره. بدونه لا تقبل Google نسخة جديدة حتى نطلب منها تغييره.
2. **مفتاح دخول Apple** للخادم. ينزل من Apple مرة واحدة فقط.
3. **مفتاح App Store Connect** للرفع، ورقم فريق Apple، وشهادة التوزيع (تنتهي هي وملفها في 1 مارس 2027).
4. **النسخ الاحتياطية** لقاعدة البيانات. فيها بيانات لاعبين: تبقى في جهاز واحد، ولا تُرسل لأحد. إذا انتقلت إلى جهازك، شغّل
   `node server/backup.mjs install` عندك وأوقفها هناك.
5. **صور وفيديوهات التسويق** الجاهزة في OneDrive. كلها تخرج من هذا المشروع من جديد (`tool/store.dart`, `tool/reel.dart`).

## قرارات تنتظرك

1. **حساب المطوّر.** إذا انتقلت اللعبة إلى حسابك: Apple تنقل التطبيق فقط بعد أن تصدر نسخة واحدة على الأقل في المتجر. إما نصدر من
   الحساب الحالي ثم ننقل، أو ننتظر حسابك ونبدأ فيه برقم تطبيق جديد (ويخسر المختبرون تقدمهم غالبًا).
2. **صفحة الخصوصية والشروط.** نُشرتا في 31 ديسمبر 2026. اقرأهما وقل لنا إذا تبي تغيّر شيئًا. وقبل الإصدار: ما يلزم من قانون PDPL في الأسفل.
3. **Google تحتاج 12 مختبرًا لمدة 14 يومًا متواصلة.** عندنا 5. هذه أبطأ خطوة، فابدأ بها.
4. **النسخة 21 على Google Play.** تم: وافقت Google ونُشرت للمختبرين في 31 ديسمبر 2026. لا قرار مطلوب.
5. **تعديلات لم تتفقا عليها:** عنوان «تدريب البطل»، والنسبة المئوية بدل رقم الضرر، وصفحة تجمع كل الأرقام.
6. **المشي.** تم القرار في 1 يناير 2027: الكل يمشي للأمام، والمفتاح شُيل من صفحة «التحكم».
7. **اسم المتجر.** اسم Rimal وحده مأخوذ. الاقتراح: «رمال: رماية الصحراء» و"Rimal: Desert Archery".
8. **الشراء داخل اللعبة.** لا شيء الآن. الاقتراح في `purchases.md`.
9. **«آهات» من Suno.** لم تُضف، لأن قاعدة اللعبة: لا موسيقى ولا ألحان.
10. **علما إيران وأفغانستان** فيهما كلمات دينية. السعودية والعراق عندنا بنخلة مكان الكلمات.
11. **Xcode 27 قبل أبريل 2027.** بعدها لا تقبل Apple تطبيقًا مبنيًا بنسخة أقدم. التفاصيل في `testflight.md`.
12. **عنوان إنترنت خاص باللعبة (domain).** نعم، ننصح به، وقبل الإصدار، لأن الروابط وتقدم لاعبي المتصفح مربوطة بالعنوان ولا نغيّره بعدها. يكلف
    تقريبًا 10 دولارات في السنة، وتشتريه أنت. ما يعطينا:
    - إيميل باسم اللعبة بدل `rimal2-game@googlegroups.com`. اليوم يقدر أي شخص يفتح مجموعة باسم قريب ويتظاهر أنه نحن. العنوان الخاص مع إعدادات
      SPF وDKIM وDMARC يصعّب هذا كثيرًا، ولا يمنعه تمامًا. واستقبال الإيميل عليه مجاني عند Cloudflare.
    - حد أقوى ضد من يغرق الخادم بالطلبات.
    - يظهر اسم Rimal في نافذة الدخول بحساب Google.
    «Private DNS» شيء آخر، إعداد في الجوال أو الشبكة، ولا يحل هذه المشكلة. وعند الشراء فعّل إخفاء بيانات المالك (WHOIS privacy).

## هل الخادم آمن من SQL Injection؟

نعم، حسب مراجعة الكود في 31 ديسمبر 2026. كل ما يكتبه اللاعب يصل إلى قاعدة البيانات كقيمة منفصلة (`?` ثم `bind`)، وليس جزءًا من نص الأمر، وأسماء الأعمدة ثابتة في
الكود. الدخول بحساب Apple وGoogle فقط مفيد لسبب آخر: لا نحفظ كلمات سر، فلا يوجد ما يُسرق. من يغيّر `server/` يلتزم بنفس الطريقة.

## قانون حماية البيانات البحريني (PDPL)

**هذه ملاحظات وليست استشارة قانونية.** لم نقدر نفتح النص الرسمي بالبرنامج، فهذا من ملخصات مكاتب محاماة. اطلب من محامٍ أن يراجعه قبل الإصدار.

- القانون رقم 30 لسنة 2018 يشمل أي شخص في البحرين يدير لعبة عامة، حتى لو كان فردًا واحدًا.
- البيانات عندنا خارج البحرين، في فرنسا. دول الاتحاد الأوروبي في قائمة الدول الـ83 المقبولة (القرار 42 لسنة 2022)، فلا يحتاج النقل إذنًا خاصًا.
  والصفحة الجديدة تقول بوضوح إنها خارج البحرين، وأين.
- **سؤالك: وين تنحفظ المعلومات، وعند أي شركة؟** عند Cloudflare، شركة أمريكية، في مركز بيانات في فرنسا. حسب ملخص مكتب Clyde & Co، القائمة
  قائمة دول، وفيها كل دول الاتحاد الأوروبي وأمريكا. لم نجد في الملخصات قائمة شركات، فاسأل المحامي عنها. ومن يسجّل الدخول يمرّ على Apple أو Google.
  و Claude يكتب الكود فقط: لا يوجد داخل اللعبة، واللعبة لا ترسل له شيئًا.
- «Cloudflare طرف ثالث ولا نتحمّل أي مسؤولية» **لا تكفي وحدها.** من يدير اللعبة يبقى مسؤولًا عن حماية البيانات حتى لو استأجر الخادم. لذلك
  تقول الشروط «في الحدود التي يسمح بها القانون».
- إذا تسرّبت بيانات، يجب إبلاغ الهيئة خلال 72 ساعة في أغلب الحالات.

**افعل قبل الإصدار:**

1. اسأل الهيئة أو محاميًا: هل يجب أن نسجّل عندها («إخطار»، المادة 14)، أم نحن معفيون؟
2. هل يجب أن يظهر اسم المسؤول وعنوانه في صفحة الخصوصية؟ الآن فيها إيميل فقط. القرار لك: أي اسم يظهر؟
3. وافق على اتفاقية معالجة البيانات (DPA) في حساب Cloudflare، أو تأكد أنها ضمن شروط الحساب.
4. راجع إيميل اللعبة كل يومين: الصفحة تعد بالرد خلال 10 أيام عمل.

المصادر: [Clyde & Co](https://www.clydeco.com/en/insights/2022/04/bahrain-issues-new-privacy-guidelines)،
[ملخص القانون](https://www.slideshare.net/slideshow/bahrainpersonaldataprotectionlawpdf/263267871)،
[النص الرسمي بالإنجليزية](https://www.lloc.gov.bh/FullEn/K3018.docx)،
[القرار 42](https://www.lloc.gov.bh/Legislation/HTM/RJIW4222).

---

# For Claude and other developers

- **Read first:** `CLAUDE.md` (rules, commands, every decision), then the file for the job:

| File | What is in it |
|---|---|
| `master-prompt.md` | the whole game in one prompt |
| `levels-and-gear.md`, `new-worlds.md` | levels, gear, worlds 4 to 7 |
| `online.md`, `../server/README.md` | duels, lists, login, team, the owner's page, the servers |
| `testflight.md` | texts for testers, and how a build goes to Apple (`tool/release`) |
| `googleplay.md` | how a build goes to Google, all forms and what was answered |
| `stores.md` | texts for the stores and the list before the release |
| `marketing.md`, `purchases.md` | plans, nothing decided |

- **Who decides:** the CEO leads the game since 30 December 2026 (the owner's words: "I want my bro to handle it now, he is the CEO"). Where these files
  say "the owner says yes", the CEO's yes counts for the game itself. What happens inside an account of the owner needs the owner too.
- **Never without a yes:** a build to TestFlight or Google, the public link, an App Store release, the web page, a deploy of a server, new testers,
  anything that costs money.
- **A new computer:** the keys above go outside the repo. `android/key.properties` names the upload key (`googleplay.md`). `APPLE_TEAM`, `ASC_KEY_ID` and
  `ASC_ISSUER_ID` are set in the shell (`testflight.md`). Cloudflare: `export XDG_CONFIG_HOME=~/.config/rimal-cloudflare`, then `npx wrangler login`
  (`server/README.md`): without that line the tool takes the account of another project.
- **Two phones meet in a live room** only with the same `teamRules` and `roomRules`. Builds 18, 19 and 20 can meet. So send iPhone, Android and web close together
  when these numbers change.
- **Not proved yet:** the login with Google on a phone, progress that comes back on a second phone, deleting a real account, a phone that folds open, a real sign-in
  on the web page.
- **Seen, not solved:** once the web page came up without pictures in Safari of the simulator, on a computer that was overloaded. The banner "mission done" stands dimmed
  behind the cards when both come at the same moment.
