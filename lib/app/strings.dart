import 'package:flutter/foundation.dart' show kIsWeb;

import '../core/balance.dart';
import '../core/faces.dart';
import '../core/gear.dart';
import '../core/lands.dart';
import '../core/profile.dart';
import '../core/sim.dart' show Helper, Lesson;
import 'online.dart';
import 'together.dart' show NoRoom, Play;

/// All text in the game, in English and Arabic.
class S {
  const S(this.ar);

  final bool ar;

  String _t(String en, String arabic) => ar ? arabic.replaceAllMapped(_number, (m) => '\u200E${m[0]}\u200E') : en;

  /// A number with its sign. Invisible marks around it keep "11%" from turning
  /// into "%11" inside Arabic text.
  static final _number = RegExp(r'[+-]?\d[\d.,]*[%×]?');

  /// An Arabic name inside English words must not turn the whole line around.
  static String _by(String name) => _arabic.hasMatch(name) ? '\u2068$name\u2069' : name;
  static final _arabic = RegExp(r'[\u0600-\u06FF]');

  /// Arabic nouns change with the number in front of them.
  static String count(int n, String one, String two, String few, String many, String hundred) {
    final r = n % 100;
    if (n == 1) return one;
    if (n == 2) return two;
    if (r >= 3 && r <= 10) return '$n $few';
    if (r >= 11) return '$n $many';
    return '$n $hundred';
  }

  String get version => _t('Rimal v8', 'رمال الإصدار 8');
  String get close => _t('Close', 'إغلاق');
  String get play => _t('PLAY', 'العب');
  String get newRun => _t('NEW RUN', 'جولة جديدة');
  String get resume => _t('Resume', 'متابعة');
  String get cont => _t('Continue', 'متابعة');
  String get missions => _t('Missions', 'المهام');
  String get gift => _t('Daily gift', 'هدية اليوم');
  String get settings => _t('Settings', 'الإعدادات');
  String get level => _t('Lv', 'مستوى');
  String get max => _t('MAX', 'الأقصى');

  /// How a world opens: by beating the boss of the one before.
  String beatToOpen(String boss) => _t('Beat the ${enemyName(boss)} to open', 'اهزم ${enemyName(boss)} لتفتحها');
  String best(int p) => _t('Best: $p%', 'أفضل مسافة: $p%');
  String get bestMark => _t('BEST', 'الأفضل');
  String roadMark(int m) => _t('ROAD MARK ${metres(m)}!', 'علامة الطريق ${metres(m)}!');
  String nextMark(int m) => _t('Next mark: ${metres(m)}', 'العلامة التالية: ${metres(m)}');
  String marksReached(int n) => _t(n == 1 ? 'Road mark reached' : '$n road marks reached', 'بلغت ${count(n, 'علامة طريق واحدة', 'علامتَي طريق', 'علامات طريق', 'علامة طريق', 'علامة طريق')}');
  String bestRoad(int m) => _t('Best: ${metres(m)}', 'أفضل مسافة: ${metres(m)}');
  String metres(int m) => _t('$m m', '$m م');
  String continueRun(int era, int p) => _t('Continue: ${eraName(era)} $p%', 'متابعة: ${eraName(era)} $p%');
  String continueLevel(int i) => _t('Continue: ${levelIn(i)}', 'متابعة: ${levelIn(i)}');
  String continueRoad(int m) => _t('Continue: $road ${metres(m)}', 'متابعة: $road ${metres(m)}');

  String eraName(int e) => switch (e) {
        0 => _t('Desert Raids', 'غارات الصحراء'),
        1 => _t('The Pearl Coast', 'ساحل اللؤلؤ'),
        2 => _t('Sarawat Heights', 'قمم السروات'),
        3 => _t('Empty Quarter Nights', 'ليالي الربع الخالي'),
        4 => _t('The Rains of Dhofar', 'خريف ظفار'),
        5 => _t('The Black Harrat', 'الحرّة السوداء'),
        _ => _t('The Arab Future', 'المستقبل العربي'),
      };
  String eraNumber(int e) => _t('Era ${const ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII'][e]}', const ['العصر الأول', 'العصر الثاني', 'العصر الثالث', 'العصر الرابع', 'العصر الخامس', 'العصر السادس', 'العصر السابع'][e]);
  String get nextWorld => _t('Next world', 'العالم التالي');
  String get previousWorld => _t('Previous world', 'العالم السابق');
  String get road => _t('Endless Road', 'الطريق بلا نهاية');
  String get roadText => _t('How far?', 'إلى أين تصل؟');
  String get tougher => _t('The enemies get tougher', 'الأعداء صاروا أقوى');

  String upgradeName(Upgrade u) => switch (u) {
        Upgrade.weapon => _t('Weapon', 'السلاح'),
        Upgrade.rate => _t('Fire rate', 'سرعة الرمي'),
        Upgrade.income => _t('Income', 'الدخل'),
      };

  // ---- heroes and weapons ----

  String get collection => _t('My gear', 'عتادي');
  String get heroesTab => _t('Heroes', 'الأبطال');
  String get weaponsTab => _t('Weapons', 'الأسلحة');
  String get outfits => _t('Outfits', 'الأزياء');
  String get use => _t('Use', 'استخدم');
  String get using => _t('In use', 'مستخدم');
  String get buyFor => _t('Buy', 'شراء');
  String get notEnough => _t('Not enough gold', 'الذهب لا يكفي');
  String get unlockHeroFirst => _t('Get this hero first', 'احصل على البطل أولًا');
  String get damage => _t('Damage', 'الضرر');
  String get speed => _t('Speed', 'السرعة');
  String get headStat => _t('Headshot', 'إصابة الرأس');
  String get goldStat => _t('Gold', 'الذهب');
  String get xpStat => _t('Powers', 'القوى');
  String get calmStat => _t('Dizzy', 'الدوار');
  String get strength => _t('Your strength', 'قوتك');

  /// Under the weapons: what he paid for on the home screen is not lost.
  String everyWeapon(int weapon, int rate) => _t('Weapon Lv $weapon and Fire rate Lv $rate\ncount for every weapon', 'مستوى السلاح $weapon وسرعة الرمي $rate\nيُحسبان لكل سلاح');

  String weaponName(int i) => [
        _t('Hunting bow', 'قوس الصيد'),
        _t('Recurve bow', 'القوس المعقوف'),
        _t('Horn bow', 'قوس القرون المركّب'),
        _t('Royal bow', 'القوس الملكي'),
        _t('Matchlock', 'بندقية الفتيل'),
        _t('Long musket', 'البندقية الطويلة'),
        _t('Silver scatter musket', 'البندقية الفضية'),
        _t('Ornate musket', 'البندقية المزخرفة'),
        _t('Meteorite bow', 'قوس النيزك'),
        _t('Frankincense bow', 'قوس اللبان'),
        _t('Double barrel', 'البندقية المزدوجة'),
        _t('Thunder gun', 'بندقية الرعد'),
        _t('Light bow', 'قوس الضوء'),
      ][i];

  String weaponText(int i) => [
        _t('Steady and easy to aim', 'متوازن وسهل التصويب'),
        _t('Shoots fast, hits softer', 'رمي سريع وضربة أخف'),
        _t('Headshots hurt much more', 'إصابة الرأس أقوى بكثير'),
        _t('Slow and strong, and goes through one enemy', 'بطيء وقوي، ويخترق عدوًّا'),
        _t('One strong ball at a time', 'كرة قوية في كل طلقة'),
        _t('Very strong, very slow, and goes through one enemy', 'قوية جدًّا وبطيئة، وتخترق عدوًّا'),
        _t('Three balls at once, best up close', 'ثلاث كرات معًا، والأفضل عن قرب'),
        _t('Also hurts everyone next to the target', 'تصيب أيضًا من حول الهدف'),
        _t('Every arrow jumps on to two more enemies', 'كل سهم يقفز إلى عدوّين آخرين'),
        _t('Its resin slows down everyone it hits', 'صمغه يبطئ كل من يصيبه'),
        _t('Two quick shots, one after the other', 'طلقتان سريعتان متتاليتان'),
        _t('Pushes enemies back, and goes through two', 'تدفع الأعداء للوراء، وتخترق عدوّين'),
        _t('Every fifth arrow is light: very strong, and goes through all', 'كل خامس سهم من ضوء: قوي جدًّا ويخترق الجميع'),
      ][i];

  String get bowKind => _t('Bow', 'قوس');
  String get gunKind => _t('Gun', 'بندقية');
  String get everySecond => _t('shots a second', 'رمية في الثانية');
  String get thanYours => _t('vs yours', 'عن سلاحك');
  String get likeYours => _t('Same as yours', 'مثل سلاحك');
  String get goodAgainst => _t('Good against', 'الأفضل ضد');
  String foes(Foes f) => switch (f) {
        Foes.groups => _t('Groups', 'المجموعات'),
        Foes.big => _t('Big ones', 'الكبار'),
        Foes.near => _t('Close ones', 'القريبين'),
        Foes.far => _t('Far ones', 'البعيدين'),
        Foes.fast => _t('Fast ones', 'السريعين'),
        Foes.shields => _t('Shield men', 'أصحاب التروس'),
        Foes.all => _t('All the same', 'الجميع بالتساوي'),
      };

  String get newWeapon => _t('NEW WEAPON!', 'سلاح جديد!');
  String get useIt => _t('Use it', 'استخدمه');
  String get keepMine => _t('Keep mine', 'أُبقي سلاحي');
  String atWeaponLevel(int l) => _t('Comes with weapon level $l', 'يأتي مع مستوى السلاح $l');
  String afterBoss(String boss) => _t('Beat the ${enemyName(boss)}', 'اهزم ${enemyName(boss)}');

  String heroName(int i) => [
        _t('The Archer', 'الرامي'),
        _t('The Falconer', 'الصقّار'),
        _t('The Nokhatha', 'النوخذة'),
        _t('The Tower Guard', 'حارس البرج'),
        _t('The Knight', 'الفارس'),
        _t('The Hunter', 'الصيّاد'),
        _t('The Tracker', 'قصّاص الأثر'),
      ][i];

  String heroText(int i) => [
        _t('Calm and balanced', 'هادئ ومتوازن'),
        _t('His falcon strikes an enemy every ${falconEvery.round()} seconds', 'صقره ينقضّ على عدو كل ${falconEvery.round()} ثوانٍ'),
        _t('His net holds near enemies every ${netEvery.round()} seconds, +15% gold', 'شبكته تمسك الأعداء القريبين كل ${netEvery.round()} ثوانٍ، ويكسب +15% ذهبًا'),
        _t('Starts with one Second Wind, but shoots 8% slower', 'يبدأ بنَفَس ثانٍ، لكن رميه أبطأ بنسبة 8%'),
        _t('His headshots do +0.6× damage', 'إصابته للرأس أقوى بمقدار 0.6×'),
        _t('His Saluki guards him and holds whoever comes close', 'كلبه السلوقي يحرسه، ويمسك كل من يقترب منه'),
        _t('His first hit on every enemy is 1.8× as strong', 'أول إصابة له لكل عدو أقوى 1.8×'),
      ][i];

  // ---- training his falcon, his net and his dog ----

  String helperName(Helper h) => switch (h) {
        Helper.falcon => _t('His falcon', 'صقره'),
        Helper.net => _t('His net', 'شبكته'),
        Helper.hound => _t('His Saluki', 'كلبه السلوقي'),
      };
  String trainHelper(Helper h) => switch (h) {
        Helper.falcon => _t('Train the falcon', 'درّب الصقر'),
        Helper.net => _t('Better net', 'طوّر الشبكة'),
        Helper.hound => _t('Train the dog', 'درّب السلوقي'),
      };
  String get trainNow => _t('Train', 'درّب');
  /// What each of them does without any training.
  String helperJob(Helper h) => switch (h) {
        Helper.falcon => _t('Comes down from the sky and strikes, birds first', 'ينقضّ من السماء، ويبدأ بالطيور'),
        Helper.net => _t('Holds the closest enemies where they stand', 'تمسك أقرب الأعداء في مكانهم'),
        Helper.hound => _t('Bites whoever comes too close and holds him where he is. A heavy one breaks loose sooner', 'يعضّ كل من يقترب منه ويمسكه في مكانه، والثقيل يفلت أسرع'),
      };

  static String _secs(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  /// What one step of the training teaches.
  String lessonName(Lesson l) => switch (l) {
        Lesson.again => _t('Two in one', 'ضربتان'),
        Lesson.shield => _t('Shield breaker', 'كاسر الدروع'),
        Lesson.talons => _t('Steel talons', 'مخالب فولاذية'),
        Lesson.sooner => _t('Quick return', 'عودة أسرع'),
        Lesson.wings => _t('Wing beat', 'ضربة الجناح'),
        Lesson.birds => _t('Bird catcher', 'صيّاد الطيور'),
        Lesson.ready => _t('Quick hands', 'رمية أسرع'),
        Lesson.drag => _t('Pull back', 'السحب للخلف'),
        Lesson.longer => _t('Tight knots', 'عُقَد محكمة'),
        Lesson.trap => _t('Net on the sand', 'فخ على الرمل'),
        Lesson.bark => _t('Bark', 'النباح'),
        Lesson.fetch => _t('Treasure nose', 'جالب الكنوز'),
        Lesson.rest => _t('Tireless', 'لا يتعب'),
        Lesson.stones => _t('Stone catcher', 'صائد الأحجار'),
        Lesson.rescue => _t('Rescuer', 'المنقذ'),
      };

  String lessonText(Lesson l) => switch (l) {
        Lesson.again => _t('When its enemy falls, it strikes one more', 'إذا أسقط عدوًّا، انقضّ على عدو آخر'),
        Lesson.shield => _t('Its strike breaks a shield at once', 'انقضاضه يكسر الدرع فورًا'),
        Lesson.talons => _t('Strikes ${(talonsHit * 100).round()}% harder', 'ضربته أقوى بنسبة ${(talonsHit * 100).round()}%'),
        Lesson.sooner => _t('Comes every ${_secs(falconEvery - falconSooner)} seconds, not ${_secs(falconEvery)}', 'يأتي كل ${_secs(falconEvery - falconSooner)} ثوانٍ بدل ${_secs(falconEvery)}'),
        Lesson.wings => _t('Hurts everybody around its enemy too', 'يؤذي كل من حول عدوّه أيضًا'),
        Lesson.birds => _t('Pulls birds down to the ground', 'تُسقط الطيور على الأرض'),
        Lesson.ready => _t('Ready every ${_secs(netEvery - netSooner)} seconds, not ${_secs(netEvery)}', 'جاهزة كل ${_secs(netEvery - netSooner)} ثوانٍ بدل ${_secs(netEvery)}'),
        Lesson.drag => _t('Drags whoever it caught away from him', 'تجرّ من أمسكته بعيدًا عنه'),
        Lesson.longer => _t('Holds ${_secs(netLonger)} second longer', 'تمسك العدو ثانية إضافية'),
        Lesson.trap => _t('Stays on the sand and catches the next ones', 'تبقى على الرمل وتمسك من يمر عليها'),
        Lesson.bark => _t('Its bark slows everybody near', 'نباحه يبطئ كل الأعداء القريبين'),
        Lesson.fetch => _t('Opens chests by itself, with ${(fetchGold * 100).round()}% more gold', 'يفتح الصناديق بنفسه، وذهبها أكثر بنسبة ${(fetchGold * 100).round()}%'),
        Lesson.rest => _t('Attacks every ${_secs(houndEvery - restLess)} seconds, not ${_secs(houndEvery)}', 'يهجم كل ${_secs(houndEvery - restLess)} ثوانٍ بدل ${_secs(houndEvery)}'),
        Lesson.stones => _t('Jumps and catches stones thrown at him', 'يقفز ويلتقط الأحجار قبل أن تصيبه'),
        Lesson.rescue => _t('Saves him once in every run', 'ينقذه مرة واحدة في كل جولة'),
      };
  String get dogSaved => _t('YOUR DOG SAVED YOU!', 'كلبك أنقذك!');
  String get fullyTrained => _t('Fully trained', 'وصل أقصى تدريب');
  String get trainNotThere => _t('Does not count in duels and the Daily Challenge: there everybody is equal', 'لا يُحسب في المبارزات وتحدي اليوم: هناك الكل سواء');

  String get opened => _t('Now open', 'فُتح لك');

  String enemyName(String id) => switch (id) {
        'golem' => _t('Sand Golem', 'عملاق الرمال'),
        'captain' => _t('Corsair Captain', 'قبطان القراصنة'),
        'scorpion' => _t('Scorpion', 'العقرب'),
        'hyena' => _t('Hyena', 'الضبع'),
        'ibex' => _t('Ibex', 'الوعل'),
        'kite' => _t('Kite', 'الحدأة'),
        'corsair' => _t('Corsair', 'القرصان'),
        'marine' => _t('Marine', 'البحّار'),
        'brute' => _t('Clubman', 'صاحب الهراوة'),
        'jackal' => _t('Jackal', 'ابن آوى'),
        'wolf' => _t('Wolf', 'الذئب'),
        'bear' => _t('Bear', 'الدب'),
        'vulture' => _t('Vulture', 'النسر'),
        'chief' => _t('Bandit Chief', 'زعيم قطّاع الطرق'),
        'locust' => _t('Giant Locust', 'الجرادة العملاقة'),
        'crab' => _t('Reef Crab', 'سلطعون الشعاب'),
        'baboon' => _t('Baboon', 'قرد الرُّبّاح'),
        'marine_s' => _t('Shield Marine', 'البحّار ذو الترس'),
        'brute_s' => _t('Shield Clubman', 'صاحب الترس'),
        'big_ibex' => _t('Great Ibex', 'الوعل العملاق'),
        'big_brute' => _t('Giant Clubman', 'العملاق صاحب الهراوة'),
        'big_bear' => _t('Great Bear', 'الدب العملاق'),
        'viper' => _t('Horned Viper', 'الأفعى المقرّنة'),
        'jerboa' => _t('Jerboa', 'الجربوع'),
        'dhabb' => _t('Dhabb Lizard', 'الضب'),
        'owl' => _t('Desert Owl', 'البومة'),
        'rider' => _t('Camel Rider', 'راكب الذلول'),
        'raider' => _t('Raider', 'قاطع الطريق'),
        'big_viper' => _t('Giant Viper', 'الأفعى العملاقة'),
        'king_dhabb' => _t('King of the Dhabbs', 'ملك الضبّان'),
        'mongoose' => _t('Mongoose', 'النمس'),
        'slinger' => _t('Slinger', 'رامي المقلاع'),
        'stork' => _t('Stork', 'اللقلق'),
        'caracal' => _t('Caracal', 'الوشق'),
        'bearer' => _t('Flag Bearer', 'حامل الراية'),
        'bull' => _t('Mountain Bull', 'الثور'),
        'big_bull' => _t('Great Bull', 'الثور العملاق'),
        'king_leopard' => _t('King of the Leopards', 'ملك النمور'),
        'beetle' => _t('Armoured Beetle', 'الخنفساء'),
        'porcupine' => _t('Porcupine', 'النيص'),
        'eagle' => _t('Armoured Eagle', 'العُقاب المدرّعة'),
        'basalt' || 'basalt_s' => _t('Basalt Man', 'رجل البازلت'),
        'big_basalt' => _t('Basalt Giant', 'عملاق البازلت'),
        'oryx' => _t('Oryx', 'المها'),
        'smith' => _t('The Smith', 'الحدّاد'),
        'volcano' => _t('Volcano Giant', 'عملاق البركان'),
        'fennec' => _t('Machine Fennec', 'الفنك الآلي'),
        'fixer' => _t('Fixer', 'المصلّح'),
        'lantern' => _t('Flying Lantern', 'الفانوس الطائر'),
        'gazelle' => _t('Mirage Gazelle', 'غزال السراب'),
        'sentinel' => _t('Shield Guard', 'حارس الدرع'),
        'camel' => _t('Machine Camel', 'الجمل الآلي'),
        'big_hawk' => _t('Giant Machine Falcon', 'الصقر الآلي العملاق'),
        'lion' => _t('Machine Lion', 'الأسد الآلي'),
        _ => _t('Crow', 'الغراب'),
      };

  /// One line of help the first time an enemy shows up.
  String enemyTip(String id) => switch (id) {
        'scorpion' => _t('Small and close to the ground', 'صغيرة وقريبة من الأرض'),
        'hyena' => _t('Fast. Aim ahead of it', 'سريع، صوّب أمامه'),
        'kite' => _t('It flies. Aim higher', 'تطير، ارفع التصويب'),
        'crow' => _t('Up and down in the air', 'يعلو ويهبط في الهواء'),
        'vulture' => _t('It dives and climbs', 'ينقضّ ثم يرتفع'),
        'locust' => _t('It jumps! Shoot when it lands', 'تقفز! أصبها حين تنزل'),
        'crab' || 'baboon' || 'jerboa' => _t('It jumps! Shoot when it lands', 'يقفز! أصبه حين ينزل'),
        'caracal' => _t('It jumps very high! Shoot when it lands', 'يقفز عاليًا جدًّا! أصبه حين ينزل'),
        'ibex' || 'bear' || 'big_ibex' || 'big_bear' || 'bull' || 'big_bull' || 'oryx' => _t('It stops, then charges. Shoot the head!', 'يتوقف ثم يهجم، أصب رأسه!'),
        'big_viper' => _t('It stops, then charges. Shoot the head!', 'تتوقف ثم تهجم، أصب رأسها!'),
        'corsair' || 'raider' => _t('He runs straight at you', 'يركض نحوك مباشرة'),
        'marine' => _t('Slow, but strong', 'بطيء لكنه قوي'),
        'marine_s' || 'brute_s' || 'big_brute' || 'smith' => _t('A shield! Shoot over it, at the head', 'معه ترس! صوّب فوقه على الرأس'),
        'brute' => _t('Many hits, or a few to the head', 'يحتاج إصابات كثيرة، أو قليلة في الرأس'),
        'jackal' => _t('They come in groups', 'تأتي في جماعات'),
        'fennec' => _t('Small, quick, and never alone', 'صغير وسريع، ولا يأتي وحده'),
        'fixer' => _t('He mends the machines. A headshot stops him!', 'يصلّح الآلات، إصابة رأسه توقفه!'),
        'lantern' => _t('Shoot it before it sets the fennec down', 'أسقطه قبل أن يُنزل الفنك'),
        'gazelle' => _t('Two are only light. The real one has a shadow', 'اثنان من ضوء، والحقيقي له ظل'),
        'sentinel' => _t('His shield fills up again. Aim at the head!', 'درعه يمتلئ من جديد، صوّب على رأسه!'),
        'camel' => _t('Two fennecs jump out of its boxes', 'يقفز من صناديقه فنكان'),
        'big_hawk' => _t('It dives, then climbs again', 'ينقضّ ثم يرتفع من جديد'),
        'lion' => _t('Its mane is a shield. Shoot when it opens!', 'لبدته درع، أصبه حين تنفتح!'),
        'wolf' => _t('Very fast', 'سريع جدًا'),
        'golem' || 'chief' => _t('Shoot the boulders out of the air', 'أصب الصخور وهي في الهواء'),
        'captain' => _t('He calls his men again and again', 'ينادي رجاله مرة بعد مرة'),
        'viper' => _t('Low on the sand, and quick', 'تزحف على الرمل بسرعة'),
        'dhabb' || 'king_dhabb' => _t('It digs in. Shoot when it comes up', 'يختفي تحت الرمل، أصبه حين يخرج'),
        'owl' => _t('It waits in the air, then dives. Be quick!', 'تحوم ثم تنقضّ، أسرع!'),
        'rider' => _t('Without his camel he goes on running', 'إذا سقط عن ذلوله أكمل راكضًا'),
        'mongoose' => _t('They come in groups', 'يأتي في جماعات'),
        'slinger' => _t('Shoot his stones out of the air', 'أصب أحجاره وهي في الهواء'),
        'stork' => _t('Far up and down in the air', 'يعلو كثيرًا ويهبط'),
        'bearer' => _t('Everyone is faster behind his flag. Beat him first!', 'الكل أسرع خلف رايته، اهزمه أولًا!'),
        'king_leopard' => _t('A headshot stops his leap', 'إصابة رأسه توقف قفزته'),
        'beetle' => _t('A hard shell! Aim at the head', 'درعها قوي! صوّب على رأسها'),
        'eagle' => _t('Armour on its body! Aim at the head', 'درعها على جسمها! صوّب على رأسها'),
        'porcupine' => _t('It rolls up. Shoot when it opens', 'يتكوّر على نفسه، أصبه حين يفتح'),
        'basalt' || 'big_basalt' => _t('It breaks into two', 'ينكسر إلى اثنين'),
        'volcano' => _t('A boulder, and stones after it. Shoot them down!', 'يرمي صخرة وبعدها أحجار، أصبها في الهواء'),
        _ => '',
      };

  // ---- the enemy book ----

  String meetIn(String id, int level) => _t('Meet it in ${levelIn(level)}', '${const {'locust', 'kite', 'scorpion', 'viper', 'big_viper', 'owl', 'beetle', 'eagle'}.contains(id) ? 'تلقاها' : 'تلقاه'} في ${levelIn(level)}');
  String beatMore(int n) => _t('Beat $n more', 'اهزم $n بعد');
  String get angry => _t('He is angry!', 'لقد غضب!');
  String easier(int p) => _t('Next try: enemies $p% weaker', 'المحاولة القادمة: الأعداء أضعف $p%');

  // ---- levels ----

  String levelName(int i, {bool hard = false}) => _t('Level ${i % 10 + 1}${hard ? ' · Hard' : ''}', 'المرحلة ${i % 10 + 1}${hard ? ' · صعب' : ''}');
  String get normal => _t('Normal', 'عادي');
  String get hard => _t('Hard', 'صعب');
  String get hardLevels => _t('Hard levels', 'المراحل الصعبة');
  String get goalHard => _t('Win against stronger enemies', 'اغلب أعداءً أقوى');
  String get newMedal => _t('New medal!', 'وسام جديد!');
  String levelIn(int i) => _t('${eraName(i ~/ 10)} · Level ${i % 10 + 1}', '${eraName(i ~/ 10)} · المرحلة ${i % 10 + 1}');
  String get map => _t('Levels', 'المراحل');
  String round(int n) => _t('Round $n', 'الجولة $n');
  String get goalWin => _t('Win the level', 'اكسب المرحلة');
  String goalHeads(int n) => _t('Beat $n with a headshot', 'اهزم ${count(n, 'عدوًا واحدًا', 'عدوين', 'أعداء', 'عدوًا', 'عدو')} بإصابة رأس');
  String goalNear(int m) => _t('Nobody closer than ${metres(m)}', 'لا يقترب أحد أكثر من ${metres(m)}');
  String get enemiesHere => _t('Enemies', 'الأعداء');
  String get firstPrize => _t('First win', 'أول فوز');
  String get locked => _t('Win the level before it', 'اكسب المرحلة التي قبلها');
  String get levelWon => _t('LEVEL WON!', 'فزت بالمرحلة!');
  /// All three stars.
  String get levelPerfect => _t('PERFECT!', 'ممتاز!');
  String wayDone(int p) => _t('$p% of the way', 'قطعت $p% من الطريق');
  String get next => _t('Next level', 'المرحلة التالية');
  String get closest => _t('Closest', 'أقرب عدو');
  String almost(int p) => _t('Only $p% was left!', 'بقي $p% فقط!');
  String get levelBonus => _t('Level bonus', 'مكافأة المرحلة');
  /// How heavy an enemy is: how far a hit pushes him back. A boss is a heavy one.
  String weightName(Weight w) => switch (w) { Weight.light => _t('Light', 'خفيف'), Weight.mid => _t('Medium', 'متوسط'), _ => _t('Heavy', 'ثقيل') };
  String weightText(Weight w) => switch (w) {
        Weight.light => _t('Hits push him far back', 'الإصابة تدفعه بعيدًا'),
        Weight.mid => _t('Hits push him back a little', 'الإصابة تدفعه قليلًا'),
        _ => _t('Hits hardly move him', 'الإصابة بالكاد تحركه'),
      };
  String newEnemy(String? id) => _t('New: ${id == null ? unknown : enemyName(id)}', 'جديد: ${id == null ? unknown : enemyName(id)}');

  /// The name of an enemy he has not met yet.
  String get unknown => _t('?', '؟');

  // ---- gear ----

  String get gearTitle => _t('Gear', 'العتاد');
  String slotName(Slot s) => switch (s) {
        Slot.quiver => _t('Quiver', 'الجعبة'),
        Slot.boots => _t('Boots', 'الحذاء'),
        Slot.guard => _t('Arm guard', 'واقي الذراع'),
        Slot.skin => _t('Water skin', 'القِربة'),
        Slot.glass => _t('Spyglass', 'المنظار'),
        Slot.vest => _t('Vest', 'الصديرية'),
      };
  String setName(int w) => switch (w) {
        0 => _t('Traveller', 'الرحّالة'),
        1 => _t('Pearl Diver', 'الغوّاص'),
        2 => _t('Mountain Guard', 'حارس الجبل'),
        3 => _t('Night Walker', 'ساري الليل'),
        4 => _t('Incense Trader', 'تاجر اللبان'),
        5 => _t('Master Smith', 'الحدّاد'),
        _ => _t('Inventor', 'المخترع'),
      };
  String gearName(int i) => _t(
      '${setName(gear[i].world)} ${slotName(gear[i].slot).toLowerCase()}',
      '${switch (gear[i].slot) { Slot.quiver => 'جعبة', Slot.boots => 'حذاء', Slot.guard => 'واقي', Slot.skin => 'قِربة', Slot.glass => 'منظار', Slot.vest => 'صديرية' }} ${setName(gear[i].world)}');
  String gearText(Slot s, double v) {
    final p = '${(v * 100).round()}%';
    return switch (s) {
      Slot.quiver => _t('+$p damage', '+$p ضرر'),
      Slot.boots => _t('+$p faster powers', '+$p سرعة القوى'),
      Slot.guard => _t('+$p fire rate', '+$p سرعة رمي'),
      Slot.skin => _t('+$p gold', '+$p ذهب'),
      Slot.glass => _t('+$p headshot damage', '+$p ضرر الرأس'),
      Slot.vest => _t('$p shorter dizziness', 'دوار أقصر $p'),
    };
  }

  String get vestExtra => _t('Step 5: one more Second Wind', 'الدرجة 5: نَفَس ثانٍ إضافي');
  String setText(int pieces) => switch (pieces) {
        2 => _t('2: +10% gold', 'قطعتان: +10% ذهب'),
        4 => _t('4: +15% damage', '4 قطع: +15% ضرر'),
        _ => _t('6: extra power at the start', '6 قطع: قوة إضافية في البداية'),
      };
  String stuffName(int w) => switch (w) {
        0 => _t('Leather', 'جلد'),
        1 => _t('Pearls', 'لؤلؤ'),
        2 => _t('Iron', 'حديد'),
        3 => _t('Meteorite', 'نيزك'),
        4 => _t('Frankincense', 'لبان'),
        5 => _t('Obsidian', 'سبج'),
        _ => _t('Sun glass', 'زجاج شمسي'),
      };
  String gearWhere(int level) => _t('Win ${eraName(level ~/ 10)}, level ${level % 10 + 1}', 'اكسب ${eraName(level ~/ 10)}، المرحلة ${level % 10 + 1}');
  String step(int n) => _t('Step $n', 'الدرجة $n');
  String get improve => _t('Improve', 'طوّر');
  /// Taking the upgrades of a piece apart: the gold comes back, the material does not.
  String get apart => _t('Take apart', 'تفكيك');
  String get apartGold => _t('All the gold you paid comes back', 'يرجع لك كل الذهب الذي دفعته');
  String apartStuff(int w) => _t('${stuffName(w)} is used up', '${stuffName(w)}: لا يرجع');
  String get apartKeeps => _t('The piece stays yours, at step 1', 'القطعة تبقى لك، وترجع إلى الدرجة 1');
  String get keepSo => _t('Keep it', 'اتركها');
  String get wear => _t('Wear', 'البس');
  String get takeOff => _t('Take off', 'اخلع');
  String get worn => _t('Worn', 'ملبوس');
  String get wearBest => _t('Wear the best', 'البس الأفضل');
  String get newGear => _t('New gear!', 'عتاد جديد!');
  String get notYours => _t('Not yours yet', 'ليس عندك بعد');
  String get showLevel => _t('Show the level', 'أين المرحلة؟');
  String get again => _t('Every win', 'كل فوز');
  String get bossGoal => _t('Defeat it to win the era', 'اهزمه لتفوز بالعصر');
  String get bossOnRoad => _t('Defeat it to go on', 'اهزمه لتُكمل الطريق');
  String get shootRock => _t('Shoot the boulder!', 'أصب الصخرة قبل أن تصل!');
  String get shootLifted => _t('Shoot the boulder over his head!', 'أصب الصخرة وهي فوق رأسه!');

  // ---- what he does himself: the big strike, and what comes along the road ----

  String get bigStrike => _t('Big strike', 'الضربة الكبرى');
  String get strikeNow => _t('Press here!', 'اضغط هنا!');
  /// With a [gun] it rains balls and not arrows.
  String strikeName(Strike k, {bool gun = false}) => switch (k) {
        Strike.rain => gun ? _t('Rain of Shots', 'مطر الطلقات') : _t('Rain of Arrows', 'مطر السهام'),
        Strike.falcons => _t('Three Falcons', 'سرب الصقور'),
        Strike.net => _t('The Great Net', 'الشبكة الكبيرة'),
        Strike.push => _t('Shield Push', 'دفعة الترس'),
        Strike.spear => _t('The Long Spear', 'رمية الرمح'),
        Strike.pack => _t('The Pack', 'كلاب الصيد'),
        Strike.focus => _t("The Tracker's Eye", 'عين القصّاص'),
      };
  String strikeText(Strike k, {bool gun = false}) => switch (k) {
        Strike.rain => gun ? _t('Shots rain on every enemy', 'طلقات تنهمر على كل الأعداء') : _t('Arrows rain on every enemy', 'سهام تنهمر على كل الأعداء'),
        Strike.falcons => _t('Three falcons strike everybody and break shields', 'ثلاثة صقور تضرب الجميع وتكسر الدروع'),
        Strike.net => _t('Holds everybody, and your shots hurt them more', 'تمسك الجميع، ورمياتك تؤذيهم أكثر'),
        Strike.push => _t('Throws everybody back and breaks boulders', 'تدفع الجميع إلى الخلف وتكسر الصخور'),
        Strike.spear => _t('Flies where you aim, through everybody', 'يطير حيث تصوّب ويخترق الجميع'),
        Strike.pack => _t('Four dogs bite and hold everybody on the ground', 'أربعة كلاب تعضّ وتمسك كل من على الأرض'),
        Strike.focus => _t('Enemies are slow, and every hit is a headshot', 'الأعداء بطيئون، وكل إصابة تُحسب في الرأس'),
      };
  String get rush => _t('Rush!', 'هجمة!');
  String get rushTip => _t('Many small ones at once', 'أعداء صغار كثيرون دفعة واحدة');
  String get thief => _t('A thief!', 'لصّ الذهب!');
  String get thiefTip => _t('Shoot the purse', 'أصب الكيس قبل أن يهرب');
  String get gotAway => _t('Got away!', 'هرب!');
  String get jarTip => _t('Shoot the jar when they stand under it', 'أصب الجرّة وهم تحتها');

  String get callMen => _t('To me, men!', 'إليّ يا رجال!');
  String get shootLight => _t('Shoot the balls of light!', 'أصب كرات الضوء قبل أن تصل!');
  String get shootStone => _t('Shoot the stone!', 'أصب الحجر قبل أن يصل!');

  String get chooseTitle => _t('Choose a power', 'اختر قوة');
  String levelUp(int l) => _t('Power level $l', 'مستوى القوة $l');

  String get myPowers => _t('Your powers', 'قواك في هذه الجولة');
  static final _claw = '${(clawHit * 100).round()}%', _leap = '${(leapHit * 100).round()}%', _long = '${(leapHold * 100).round()}%', _heavy = '${(heavyHit * 100).round()}%', _call = '${((1 / callShare - 1) * 100).round()}%';

  /// [h] is what the hero has with him: a falcon, a net or a dog.
  String powerName(Power p, [Helper? h]) => switch (p) {
        Power.claw => switch (h) { Helper.net => _t('Thorny Net', 'شبكة شائكة'), Helper.hound => _t('Firm Bite', 'عضّة محكمة'), _ => _t('Sharp Talons', 'مخالب حادّة') },
        Power.call => switch (h) { Helper.net => _t('Wide Net', 'شبكة واسعة'), Helper.hound => _t('No Rest', 'مطاردة متواصلة'), _ => _t('Quick Falcon', 'صقر سريع') },
        Power.twin => _t('Twin Shot', 'الرمية المزدوجة'),
        Power.pierce => _t('Piercing', 'الاختراق'),
        Power.thorns => _t('Thorn Tips', 'رؤوس شائكة'),
        Power.crit => _t('Weak Spot', 'نقطة الضعف'),
        Power.marksman => _t('Marksman', 'القنّاص'),
        Power.quick => _t('Quick Hands', 'الأيدي السريعة'),
        Power.sandstorm => _t('Sandstorm', 'العاصفة الرملية'),
        Power.heavy => _t('Heavy Shot', 'الضربة الثقيلة'),
        Power.trade => _t('Good Trade', 'التجارة الرابحة'),
        Power.eagle => _t('Falcon Sight', 'بصر الصقر'),
        Power.wind => _t('Second Wind', 'النَّفَس الثاني'),
      };

  String powerText(Power p, [Helper? h]) => switch (p) {
        Power.claw => switch (h) {
            Helper.net => _t('Thorns in the net hurt whoever it holds', 'شوك في الشبكة يؤذي كل من تمسكه'),
            Helper.hound => _t('Your dog bites $_leap harder and holds them $_long longer', 'عضّة كلبك أقوى بنسبة $_leap ويمسكهم أطول بنسبة $_long'),
            _ => _t('Your falcon hits $_claw harder', 'ضربة صقرك أقوى بنسبة $_claw'),
          },
        Power.call => switch (h) {
            Helper.net => _t('Your net catches enemies further around', 'شبكتك تمسك أعداء أبعد حولها'),
            Helper.hound => _t('Your dog takes one more enemy before it rests', 'كلبك يهاجم عدوًّا إضافيًّا قبل أن يرتاح'),
            _ => _t('Your falcon attacks $_call more often', 'صقرك ينقضّ أكثر بنسبة $_call'),
          },
        Power.twin => _t('One more shot each time, fanned out', 'رمية إضافية كل مرة، تنتشر كالمروحة'),
        Power.pierce => _t('Shots pass through one more enemy', 'تخترق الرمية عدوًّا إضافيًّا'),
        Power.thorns => _t('Acacia thorns add 75% damage over 3 seconds', 'شوك السَّمُر يضيف 75% ضررًا خلال 3 ثوانٍ'),
        Power.crit => _t('15% more of your hits are huge', '15% إضافية من إصاباتك ضربات هائلة'),
        Power.marksman => _t('Headshots do +0.5× damage', 'إصابة الرأس أقوى بمقدار 0.5×'),
        Power.quick => _t('Shoot 18% faster', 'رمي أسرع بنسبة 18%'),
        Power.sandstorm => _t('Enemies are 12% slower', 'الأعداء أبطأ بنسبة 12%'),
        Power.heavy => _t('Hits are $_heavy stronger and push enemies back', 'إصابتك أقوى بنسبة $_heavy وتدفع العدو للوراء'),
        Power.trade => _t('+30% gold', '+30% ذهب'),
        Power.eagle => _t('Aim line is 75% longer', 'خط التصويب أطول بنسبة 75%'),
        Power.wind => _t('Survive being overrun once', 'تنجو مرة واحدة إذا وصل إليك العدو'),
      };

  /// Under the two numbers on the card of Twin Shot, and what he shoots now, on the pause screen.
  String perShot({required bool bow}) => bow ? _t('arrows each time', 'عدد السهام في كل رمية') : _t('bullets each time', 'عدد الطلقات في كل رمية');
  String shotsNow(int n, {required bool bow}) => bow
      ? _t('You shoot $n arrows each time', 'ترمي ${count(n, 'سهمًا واحدًا', 'سهمين', 'سهام', 'سهمًا', 'سهم')} في كل مرة')
      : _t('You shoot $n bullets each time', 'تطلق ${count(n, 'طلقة واحدة', 'طلقتين', 'طلقات', 'طلقة', 'طلقة')} في كل مرة');


  /// How strong these are together, now and with the card. One whole shot is 100%.
  String volleyPower(double now, double then) => _t('${percent(then)} damage, now ${percent(now)}', 'قوتها ${percent(then)}، والآن ${percent(now)}');
  String volleyNow(double now) => _t('together ${percent(now)} damage', 'قوتها معًا ${percent(now)}');
  static String percent(double v) => '${(v * 100).round()}%';

  /// What the next step of Piercing adds, and what he has of it. [left]: how strong a shot still is behind each enemy.
  String pierceMore(double left) => _t('Shots also hit the next enemy, at ${percent(left)} strength', 'تخترق الرمية عدوًّا إضافيًّا وتصيب من خلفه بقوة ${percent(left)}');
  String pierceNow(List<double> left) => _t('Behind each enemy your shot is weaker: ${left.map(percent).join(', ')}', 'رميتك تضعف خلف كل عدو: ${left.map(percent).join(' ثم ')}');

  String comboName(Combo c, [Helper? h]) => switch (c) {
        Combo.volley => _t('Tight Volley', 'رشقة متقاربة'),
        Combo.thicket => _t('Spreading Thorns', 'شوك منتشر'),
        Combo.briar => _t('Thorn Storm', 'عاصفة الشوك'),
        Combo.steady => _t('Steady Hand', 'اليد الثابتة'),
        Combo.hammer => _t('Hammer Blow', 'ضربة المطرقة'),
        Combo.prize => _t("Marksman's Prize", 'جائزة القنّاص'),
        Combo.pair => switch (h) { Helper.net => _t('Two Nets', 'شبكتان'), Helper.hound => _t('Two Salukis', 'سلوقيّان'), _ => _t('Two Falcons', 'صقران') },
        Combo.marked => _t('Marked Prey', 'طريدة مكشوفة'),
      };

  String comboText(Combo c, [Helper? h]) => switch (c) {
        Combo.volley => _t('Your shots fly close together', 'رمياتك تطير متقاربة'),
        Combo.thicket => _t('Thorns jump to the next enemy', 'الشوك ينتقل إلى أقرب عدو'),
        Combo.briar => _t('Thorns slow enemies by 25%', 'الشوك يبطئ العدو بنسبة 25%'),
        Combo.steady => _t('Every 4th headshot is huge', 'كل رابع إصابة رأس ضربة هائلة'),
        Combo.hammer => _t('Every 5th shot throws them back', 'كل خامس رمية تقذف العدو بعيدًا'),
        Combo.prize => _t('+50% gold for headshots', '+50% ذهب من إصابات الرأس'),
        Combo.pair => switch (h) { Helper.net => _t('Two nets fly at once', 'ترمي شبكتين معًا'), Helper.hound => _t('A second dog runs along', 'يركض معه كلب ثانٍ'), _ => _t('A second falcon comes along', 'يأتي معه صقر ثانٍ') },
        Combo.marked => switch (h) {
            Helper.net => _t('+50% damage to whoever it caught', '+50% ضرر على من أمسكته الشبكة'),
            Helper.hound => _t('+50% damage to whoever he bit', '+50% ضرر على من عضّه كلبك'),
            _ => _t('+50% damage to whoever it struck', '+50% ضرر على من ضربه صقرك'),
          },
      };

  /// Two friends hit the same enemy at the same time.
  String get pairHit => _t('Together!', 'مع بعض!');
  String get newBest => _t('NEW BEST!', 'رقم قياسي جديد!');
  String get treasure => _t('SKILL TREASURE!', 'كنز المهارة!');
  String get chestRule => _t('Every 10th enemy drops a chest. 10 headshots in a row bring a golden one.', 'كل عاشر عدو يترك صندوقًا، و10 إصابات رأس متتالية تأتي بصندوق ذهبي.');
  String get secondWind => _t('SECOND WIND!', 'النَّفَس الثاني!');
  String get aim => _t('Aim!', 'صوّب!');

  String get tutorial => _t('Slide up and down anywhere to aim', 'حرّك إصبعك لأعلى ولأسفل في أي مكان للتصويب');
  String get tutorialHead => _t('Aim for the head: double damage!', 'صوّب على الرأس: ضرر مضاعف!');

  String get paused => _t('Paused', 'إيقاف مؤقت');
  String get restart => _t('Restart run', 'إعادة الجولة');
  String get home => _t('Home', 'الرئيسية');

  String get victory => _t('VICTORY!', 'النصر!');
  String get winBonus => _t('Victory bonus', 'مكافأة النصر');
  String get roadBonus => _t('Road bonus', 'مكافأة الطريق');
  String get lossBonus => _t('Consolation', 'جائزة ترضية');
  String get distance => _t('Distance', 'المسافة');
  String get kills => _t('Defeated', 'المهزومون');
  String get headshots => _t('Headshots', 'إصابات الرأس');
  String get byHead => _t('By headshot', 'بإصابة رأس');
  String get bestStreak => _t('Best streak', 'أفضل سلسلة');
  String shortOfBest(int p) => _t('Only $p% short of your best!', 'كنت على بُعد $p% فقط من أفضل نتيجة!');
  String metresShort(int m) => _t('Only ${metres(m)} short of your best!', 'كنت على بُعد ${metres(m)} فقط من أفضل نتيجة!');
  String bossLeft(String id, int p) => _t('The ${enemyName(id)} had only $p% health left!', 'لم يبقَ لدى ${enemyName(id)} سوى $p% من صحته!');
  String canAfford(Upgrade u, int l) => _t('You can afford ${upgradeName(u)} Lv $l now!', 'يمكنك الآن شراء ${upgradeName(u)} مستوى $l!');
  String moreGold(String n, Upgrade u, int l) => _t('Only $n more gold for ${upgradeName(u)} Lv $l', 'ينقصك $n من الذهب لشراء ${upgradeName(u)} مستوى $l');
  String get missionDone => _t('Mission complete!', 'اكتملت المهمة!');

  String mission(MissionKind k, int n) => switch (k) {
        MissionKind.kills => _t('Defeat $n enemies', 'اهزم ${count(n, 'عدوًّا واحدًا', 'عدوّين', 'أعداء', 'عدوًّا', 'عدو')}'),
        MissionKind.headshots => _t('Land $n headshots', 'أصب ${count(n, 'رأسًا واحدًا', 'رأسين', 'رؤوس', 'رأسًا', 'رأس')}'),
        MissionKind.streak => _t('Reach a $n× headshot streak', 'أصب ${count(n, 'رأسًا', 'رأسين متتاليين', 'رؤوس متتالية', 'رأسًا على التوالي', 'رأس على التوالي')}'),
        MissionKind.levels => _t(n == 1 ? 'Win a level' : 'Win $n levels', 'اكسب ${count(n, 'مرحلة واحدة', 'مرحلتين', 'مراحل', 'مرحلة', 'مرحلة')}'),
        MissionKind.bosses => _t(n == 1 ? 'Defeat a boss' : 'Defeat $n bosses', 'اهزم ${count(n, 'زعيمًا واحدًا', 'زعيمين', 'زعماء', 'زعيمًا', 'زعيم')}'),
        MissionKind.power => _t('Reach power level $n', 'صِل إلى مستوى القوة $n'),
      };

  // ---- daily challenge ----

  String get daily => _t('Daily challenge', 'تحدي اليوم');
  String get dailyRule => _t('Today everyone gets the same hero, weapon and enemies. Only skill decides.', 'اليوم للجميع البطل نفسه والسلاح نفسه والأعداء أنفسهم، والمهارة وحدها تحسم.');
  String get starGold => _t('Gold for new stars', 'ذهب النجوم الجديدة');
  String get starWon => _t('A NEW STAR!', 'نجمة جديدة!');
  String continueDaily(int m) => _t('Continue: $daily ${metres(m)}', 'متابعة: $daily ${metres(m)}');
  String nextGoal(int m) => _t('Goal: ${metres(m)}', 'الهدف: ${metres(m)}');
  String dailyBest(int m) => _t('Your best today: ${metres(m)}', 'أفضل نتيجة لك اليوم: ${metres(m)}');
  String moreStars(int n, int gold) => _t('${n == 1 ? '1 more star' : '$n more stars'} here for the star prize: +$gold gold', 'بقيت ${count(n, 'نجمة واحدة', 'نجمتان', 'نجوم', 'نجمة', 'نجمة')} هنا لجائزة النجوم: +$gold ذهب');
  String starPrizeWaits(int gold) => _t('Your star prize waits on the map: +$gold gold', 'جائزة النجوم تنتظرك في الخريطة: +$gold ذهب');
  String get thisWeek => _t('This week', 'هذا الأسبوع');
  String get weekPrize => _t('Prize of the week!', 'جائزة الأسبوع!');
  String get weekDone => _t('All prizes won', 'نلت كل الجوائز');
  String nextStar(int m) => _t('${metres(m)} more to the next star', 'بقي ${metres(m)} للنجمة التالية');
  String get share => _t('Share', 'شارك');
  String get shareTitle => _t('Show your friends', 'أرِ أصدقاءك');
  String get send => _t('Send', 'أرسل');
  String get beatMe => _t('Can you beat me?', 'هل تتخطاني؟');
  String get shareNote => _t('The words are copied too: paste them with the picture', 'نُسخ النص أيضًا: الصقه مع الصورة');
  String get tryAgain => _t('Try again', 'حاول مجددًا');
  String get loadFailed => _t('Could not load. Check your connection.', 'تعذّر التحميل. تأكد من اتصالك بالإنترنت.');
  String dailyMessage(String date, int m, String stars) => ar ? 'رمال | تحدي اليوم $date\n$stars  قطعت ${count(m, 'مترًا واحدًا', 'مترين', 'أمتار', 'مترًا', 'متر')} 🏹\nهل تتخطاني؟' : 'Rimal | Daily challenge $date\n$stars  I made it $m metres 🏹\nCan you beat me?';
  String roadMessage(int m) => ar ? 'رمال | الطريق بلا نهاية\nقطعت ${count(m, 'مترًا واحدًا', 'مترين', 'أمتار', 'مترًا', 'متر')} 🏹\nهل تتخطاني؟' : 'Rimal | Endless Road\nI made it $m metres 🏹\nCan you beat me?';
  String get records => _t('My records', 'أرقامي');
  String get roadShort => _t('Longest road', 'أطول طريق');
  String get starsLabel => _t('Stars', 'النجوم');
  String get bossesLabel => _t('Bosses', 'الزعماء');

  // ---- duels ----

  String get duel => _t('Duel a friend', 'تحدي ربعي');
  String get duelTitle => _t('1 against 1', '1 ضد 1');
  String get duelRule => _t('90 seconds. Most points win.', 'دقيقة ونصف، والأكثر نقاطًا يفوز.');
  // two friends on one road
  String get together => _t('Together', 'مع بعض');
  String get togetherRule => _t('One road. You two against them all', 'طريق واحد، وأنتما ضدهم جميعًا');
  String get teamRule => _t('One road for both. Each brings his own weapon', 'طريق واحد للاثنين، وكل واحد بسلاحه وقوته');
  String versusRule(double time) => _t('${duelLong(time)}, equal strength. $clashEvery headshots in a row send an enemy to a friend. Most points win', '${duelLong(time)} وقوة متساوية. $clashEvery في الرأس ورا بعض ترسل عدوًا إلى صديقك، والأكثر نقاطًا يفوز');
  String get sidesRule => _t('Two against two. A power or a big strike of one works for both', 'اثنين ضد اثنين. المهارة والضربة الكبيرة لواحد تنفع الاثنين');
  /// How long a live duel takes, in words and short.
  String duelLong(double time) => switch (time.round()) { 90 => _t('90 seconds', 'دقيقة ونصف'), 120 => _t('2 minutes', 'دقيقتان'), final n => _t('${n ~/ 60} minutes', '${n ~/ 60} دقائق') };
  String get duelRules => _t('Weapon and time', 'السلاح والوقت');
  String get sameWeapon => _t('The same weapon and strength for everybody', 'نفس السلاح ونفس القوة للكل');
  String get anyWeapon => _t('The game chooses', 'اللعبة تختار');
  String get howLong => _t('How long?', 'كم المدة؟');
  String get asked => _t('Asked', 'أرسلنا له');
  String wantsYou(String name) => _t('${_by(name)} wants to be your friend here', '$name يبي يضيفك لربعه');
  String joinsList(String group) => group.isEmpty ? _t('His friends will see your name and your results', 'ربعه يشوفون اسمك ونتائجك') : _t('You join "$group". They see your name and your results', 'تدخل «$group»، ويشوفون اسمك ونتائجك');
  String get agree => _t('Yes, add me', 'موافق');
  String nowFriends(String name) => _t('${_by(name)} is one of your friends now', '$name صار من ربعك');
  String eyeOf(String name) => _t('${_by(name)}: The Tracker\'s Eye', 'عين القصّاص من $name');
  String get eyeSlow => _t('Enemies are slow for a moment, for both of you', 'الأعداء يبطؤون شوي، لكم أنتم الاثنين');
  String get clashHow => _t('$clashEvery headshots in a row', '$clashEvery في الرأس ورا بعض');
  String clashHowMore(String name) => _t('send an enemy to ${_by(name)}', 'ترسل عدوًا إلى $name');
  String get clashHowMany => _t('send an enemy to your rivals, in turn', 'ترسل عدوًا إلى خصومك بالدور');
  String fromHim(String name) => _t('From ${_by(name)}', 'من $name');
  String get sendBackHow => _t('A headshot sends him back', 'اضربه في الرأس ويرجع له');
  String reachedHim(String name) => _t('They reached ${_by(name)}!', 'وصلوا إلى $name!');
  String get reachedYou => _t('They reached you!', 'وصلوا إليك!');
  String pointsFor(String name, int n) => _t('${_by(name)} +$n', '$name \u2066+$n\u2069');
  String lastSeconds(int n) => _t('Last $n seconds', 'آخر $n ثانية');
  String get allDouble => _t('All points count double', 'كل النقاط مضاعفة');
  String get sentWord => _t('Enemies sent', 'أعداء أرسلهم');
  String get teamTab => _t('One team', 'فريق واحد');
  String get soloTab => _t('Each for himself', 'كل واحد لنفسه');
  String get sidesTab => _t('2 against 2', '2 ضد 2');
  String get versusLive => _t('Live, 2 to 4 players, or 2 against 2', 'مباشر، من 2 إلى 4\u00A0لاعبين، أو\u00A02\u00A0ضد\u00A02');
  String get onlyTwo => _t('This one is for two only', 'هذي لاثنين بس');
  String missing(int n) => _t(n == 1 ? 'One more friend for 2 against 2' : '$n more friends for 2 against 2', n == 1 ? 'باقي واحد عشان تلعبون 2 ضد 2' : 'باقي $n عشان تلعبون 2 ضد 2');
  String get threeCan => _t('With three you can play each for himself', 'أنتم ثلاثة: تقدرون تلعبون كل واحد لنفسه');
  String get tapPartner => _t('Tap a friend to have him on your team', 'اضغط على صديقك ليكون معك');
  String get yourTeam => _t('Your team', 'فريقك');
  String get theirTeam => _t('Their team', 'فريقهم');
  String beginsIn(int n) => _t('We start without the others in $n s', 'نبدأ بدون الباقي ${inSeconds(n)}');
  String theyAreReady(String names) => _t('$names are ready and wait for you', '$names جاهزين وينتظرونك');
  String get theyPlay => _t('They are playing. You are in the next game', 'يلعبون الحين، وتدخل معهم الجولة الجاية');
  String oldGame(String name) => _t('${_by(name)} has to update the game to come in', '$name لازم يحدّث اللعبة عشان يدخل');
  String get wholeGroup => _t('The whole group', 'كل المجموعة');
  String seekingGroup(String name) => _t('The room of "$name". Whoever taps it comes in here', 'غرفة «$name». كل من يضغط عليها يدخل هنا');
  /// Several names in one line.
  String names(List<String> all) => all.length < 2 ? all.join() : ar ? all.join(' و') : '${all.sublist(0, all.length - 1).join(', ')} and ${all.last}';
  // the cards
  String get shuffle => _t('Shuffle', 'اخلط');
  String shufflesLeft(int n) => _t(n == 1 ? 'Once' : '$n times', n == 1 ? 'مرة وحدة' : (n == 2 ? 'مرتين' : '$n مرات'));
  String forBoth(String name) => _t('The card of ${_by(name)} is yours too', 'بطاقة $name لك أيضًا');
  String get bothGet => _t('Every card works for both of you', 'كل بطاقة تنفعكم أنتم الاثنين');
  String get helpsYou => _t('Your friend helps you!', 'فزعة!');
  String place(int n) => _t(switch (n) { 1 => 'FIRST', 2 => 'SECOND', 3 => 'THIRD', _ => 'FOURTH' }, switch (n) { 1 => 'المركز الأول', 2 => 'المركز الثاني', 3 => 'المركز الثالث', _ => 'المركز الرابع' });
  String get everyOther => _t('The others', 'كل واحد منهم');
  String get allLeft => _t('All others have left', 'خرج كل الباقين');
  String get playVersus => _t('Play now', 'العبوا الحين');
  String get versusWord => _t('VS', 'ضد');
  // what waits for him when he comes back
  String get caravan => _t('Your caravan', 'قافلتك');
  String get caravanFull => _t('Loaded with gold', 'محمّلة بالذهب');
  String caravanIn(int minutes) => minutes >= 60 ? _t('Full in ${minutes ~/ 60} h ${minutes % 60} min', 'تمتلئ بعد ${minutes ~/ 60} س ${minutes % 60} د') : _t('Full in $minutes min', 'تمتلئ بعد $minutes د');
  String get chestToday => _t("Today's chest", 'صندوق اليوم');
  String dayGoal(DayGoal g) => switch (g) { DayGoal.gift => gift, DayGoal.daily => daily, DayGoal.runs => _t('$dayRuns runs', '$dayRuns جولات'), DayGoal.heads => _t('$dayHeads headshots', '$dayHeads في الرأس') };
  String get chestGone => _t('A new one tomorrow', 'غدًا صندوق جديد');
  String winRow(int n) => _t('Win streak: $n', 'سلسلة الفوز: $n');
  String rowGives(double full) => full >= 1 ? _t('Next level: your big strike is ready at once', 'المرحلة القادمة: ضربتك الكبيرة جاهزة من البداية') : _t('Next level: your big strike starts ${(full * 100).round()}% full', 'المرحلة القادمة: ضربتك الكبيرة تبدأ من ${(full * 100).round()}%');
  String rowOver(int n) => _t('Your win streak of $n is over', 'انتهت سلسلة الفوز ($n)');
  String rowEnds(int n) => _t('Restarting ends your win streak of $n', 'الإعادة تنهي سلسلة الفوز ($n)');
  // what a game with a friend brings
  String get onlineTitle => _t('Online prize today', 'جائزة الأونلاين اليوم');
  String get onlineToday => _t('Today', 'اليوم');
  String get onlineBoth => _t('For both, win or lose', 'لكما معًا، فزت أو خسرت');
  String onlineGame(int n, int of) => n == 1 ? _t('First online game today', 'أول لعبة أونلاين اليوم') : _t('Online game $n of $of today', 'لعبة أونلاين $n من $of اليوم');
  String onlineShort(int seconds) => _t('The online prize needs $seconds seconds of play', 'جائزة الأونلاين تحتاج $seconds ثانية لعب');
  // the room that stays
  String get room => _t('Room', 'الغرفة');
  String ofSeats(int n, int of) => _t('$n of $of', '$n من $of');
  String get cancelRoom => _t('Close room', 'إلغاء الغرفة');
  String get backToRoom => _t('Back to the room', 'ارجع للغرفة');
  String get myGear => _t('My gear', 'عدّل عتادك');
  String get roomStays => _t('Waiting for your friend. You can leave this page, the room stays', 'بانتظار صديقك. تقدر تطلع وترجع، الغرفة باقية');
  String seeking(String name) => _t('Looking for ${_by(name)}. He has to open this page and tap your name', 'ندوّر على $name. لازم يفتح «مع بعض» ويضغط على اسمك');
  String get playWith => _t('Play with', 'العب مع');
  String mateReady(String name) => _t('${_by(name)} is ready and waits for you', '$name جاهز وينتظرك');
  String mateCame(String name) => _t('${_by(name)} is in the room!', 'وصل $name إلى الغرفة!');
  String get pauseToGo => _t('Pause to go to him', 'وقّف اللعبة عشان تروح له');
  String lifted(String name) => _t('We made the weapon of ${_by(name)} stronger, so you can walk together', 'قوّينا سلاح $name عشان تمشون مع بعض');
  String get playTogether => _t('Play together', 'العبوا مع بعض');
  String get haveCode => _t('Got a code?', 'عندك رمز؟');
  String get codeHint => _t('Code or link', 'الرمز أو الرابط');
  String get wrongCode => _t('Six letters and numbers', 'الرمز ستة حروف وأرقام');
  String get enterRoom => _t('Join', 'ادخل');
  String get makeRoom => _t('With a friend', 'مع ربعك');
  /// What the two can call to each other during a run, see [TeamPlay.signs].
  String teamSign(int i) => switch (i) { 0 => _t('Well done!', 'كفو!'), 1 => _t("Let's go!", 'يلا!'), 2 => _t('Watch out!', 'انتبه!'), _ => _t('The head!', 'الراس!') };
  String get teamSigns => _t('Call to your friend', 'كلّم ربعك');
  String pairHits(int n) => _t('Together: $n', 'مع بعض: $n');
  String get strikesJoined => _t('BOTH AT ONCE!', 'ضربة مع بعض!');
  String get strikesJoinedText => _t('Both strikes are stronger', 'الضربتان أقوى');
  String get hitsTogether => _t('Hits together', 'ضربات مع بعض');
  String get beaten => _t('Beaten', 'هزم');
  String get headsHit => _t('Headshots', 'في الرأس');
  String get roomCode => _t('Room code', 'رمز الغرفة');
  String get sendInvite => _t('Send the invite', 'أرسل الدعوة');
  String get waitsFriend => _t('Waiting for your friend', 'بانتظار صديقك');
  String waitsFor(String name) => _t('Waiting for ${_by(name)}', 'بانتظار $name');
  String get ready => _t('Ready', 'جاهز');
  String inSeconds(int n) => _t('in $n s', 'بعد ${count(n, 'ثانية واحدة', 'ثانيتين', 'ثوانٍ', 'ثانية', 'ثانية')}');
  String get notReady => _t('Not yet', 'لحظة');
  String get connecting => _t('Connecting', 'جاري الاتصال');
  String get noLine => _t('No connection. Trying again', 'انقطع الاتصال، نحاول مرة ثانية');
  String noRoom(NoRoom why) => switch (why) {
        NoRoom.none => _t('This room is gone. Ask for a new code.', 'هذه الغرفة ما عادت موجودة. اطلب رمزًا جديدًا.'),
        NoRoom.full => _t('This room is full.', 'الغرفة ممتلئة.'),
        NoRoom.old => _t('You two have different versions of the game. Update it on both phones.', 'نسختا اللعبة مختلفتان. حدّثوا اللعبة في الجوالين.'),
      };
  String mateLeft(String name) => _t('${_by(name)} has left', 'خرج $name');
  String mateChooses(String name) => _t('${_by(name)} is choosing', '$name يختار');
  String theyChoose(String names) => _t('$names are choosing', '$names يختارون');
  String matePaused(String name) => _t('${_by(name)} has paused', '$name أوقف اللعبة');
  String mateSilent(String name) => _t('We cannot hear ${_by(name)}', 'النت ضعيف عند $name');
  String aloneIn(int n) => _t('You go on alone in $n s', 'تكمل وحدك ${inSeconds(n)}');
  String waitsStill(int n) => _t('We wait for him $n s more', 'ننتظره ${count(n, 'ثانية واحدة', 'ثانيتين', 'ثوانٍ', 'ثانية', 'ثانية')}');
  String stillPlays(String name) => _t('${_by(name)} is still playing', '$name ما زال يلعب');
  String hisTime(int n) => _t('$n s left', 'بقي له ${count(n, 'ثانية واحدة', 'ثانيتان', 'ثوانٍ', 'ثانية', 'ثانية')}');
  String hePauses(String name) => _t('Paused', 'موقّف');
  String get cutOff => _t('Offline', 'انقطع');
  String pickIn(int n) => _t('The game chooses in $n s', 'اللعبة تختار لك ${inSeconds(n)}');
  String get allWaitAMinute => _t('The others are waiting for you. After a minute they go on without you', 'الباقي ينتظرونك، وبعد دقيقة يكملون بدونك');
  String waitsAMinute(String name) => _t('${_by(name)} is waiting for you. After a minute he goes on alone', '$name ينتظرك، وبعد دقيقة يكمل وحده');
  String get noWinner => _t('LINE BROKEN', 'انقطع الاتصال');
  String get noWinnerText => _t('Nobody has won. Play again?', 'ما فاز أحد. تلعبون مرة ثانية؟');
  String get playAgain => _t('Once more', 'مرة ثانية');
  String mateAway(String name) => _t('${_by(name)} is offline', 'انقطع $name');
  String get goAlone => _t('Go on alone for now', 'أكمل وحدك إلى أن يرجع');
  String mateBack(String name) => _t('${_by(name)} is back!', 'رجع $name!');
  String get comingBack => _t('Getting you back into the run', 'نرجعك إلى الجولة');
  String get runsDiffer => _t('The two phones did not agree. Please start again.', 'اختلف الجوالان. ابدؤوا من جديد.');
  String pairBest(int m) => _t('Best together: ${metres(m)}', 'أبعد مسافة معًا: ${metres(m)}');
  String get newPairBest => _t('YOUR BEST TOGETHER!', 'أبعد مسافة معًا!');
  String get leaveRoom => _t('Leave', 'اخرج');
  String mateWaits(String name) => _t('${_by(name)} is waiting for you', '$name ينتظرك');
  String roomMessage(String code, Play play, [double time = clashUsual]) {
    final what = switch (play) {
      Play.team => ar ? 'رمال | تعال نلعب مع بعض 🏹\nطريق واحد، وأنا وأنت ضدهم كلهم.' : 'Rimal | Come and play with me 🏹\nOne road, you and me against all of them.',
      Play.solo => ar ? 'رمال | أتحداكم 🏹\nمباشر، من 2 إلى 4، ${duelLong(time)}، والأكثر نقاطًا يفوز.' : 'Rimal | I challenge you 🏹\nLive, 2 to 4 players, ${duelLong(time)}, most points win.',
      Play.sides => ar ? 'رمال | نلعب 2 ضد 2 🏹\nمباشر، ${duelLong(time)}، واختار فريقك.' : 'Rimal | Let us play 2 against 2 🏹\nLive, ${duelLong(time)}, choose your team.',
    };
    return '$what ${ar ? 'افتح الرابط، أو اكتب الرمز $code:' : 'Open the link, or enter the code $code:'}';
  }
  String get friends => _t('My friends', 'ربعي');
  String get withFriend => _t('Against a friend', 'ضد ربعك');
  String get byLink => _t('Challenge by link', 'تحدي برابط، يلعبه بعدين');
  String against(String name) => _t('Against ${_by(name)}', 'ضد $name');
  String get playAndSend => _t('Play and send', 'العب وأرسل');
  String get pasteLink => _t('Got a link? Paste it', 'وصلك رابط؟ الصقه هنا');
  String get noLink => _t('Copy the link first, then tap here', 'انسخ الرابط أولًا، ثم اضغط هنا');
  String get trainers => _t('Trainers', 'المدربون');
  String trainerOf(int n, int all) => _t('Computer player $n of $all', 'لاعب كمبيوتر، $n من $all');
  String trainerIs(int n, String name) => _t('Trainer $n: $name', 'المدرب $n: $name');
  String trainersBeaten(int n, int all) => _t('Computer players, $n of $all beaten', 'لاعبو كمبيوتر، غلبت $n من $all');
  String get trainersRule => _t('Computer players. Beat them one after the other', 'لاعبو كمبيوتر، اغلبهم واحدًا بعد الآخر');
  String trainerGoal(int n, String prize) => _t('Beat them up to trainer $n and get: $prize', 'اغلبهم حتى المدرب $n وتحصل على: $prize');
  String trainerTask(int n) => _t('Get more than $n points in 90 seconds', 'اجمع أكثر من ${points(n)} في دقيقة ونصف');
  String get headDouble => _t('A headshot brings twice the points', 'إصابة الرأس تعطيك ضعف النقاط');
  String get trainerBeaten => _t('Beaten', 'غلبته');
  String trainerFirst(int n) => _t('Beat trainer $n first', 'اغلب المدرب $n أولًا');
  static const _trainerNames = [('Salem', 'سالم'), ('Rashid', 'راشد'), ('Jassim', 'جاسم'), ('Khalfan', 'خلفان'), ('Mubarak', 'مبارك'), ('Ghanim', 'غانم'), ('Saif', 'سيف'), ('Nasser', 'ناصر'), ('Hamad', 'حمد'), ('Bu Fahad', 'بو فهد')];
  String trainerName(int n) => ar ? _trainerNames[n - 1].$2 : _trainerNames[n - 1].$1;
  String get trainersDone => _t('You beat every trainer', 'غلبت كل المدربين');
  String points(int n) => _t(n == 1 ? '1 point' : '$n points', count(n, 'نقطة واحدة', 'نقطتان', 'نقاط', 'نقطة', 'نقطة'));
  String toBeat(int n) => _t('To beat: ${points(n)}', 'اغلب ${points(n)}');
  String inviteFrom(String name) => name.isEmpty ? _t('A friend challenges you', 'واحد من ربعك يتحداك') : _t('${_by(name)} challenges you', '$name يتحداك');
  String get accept => _t('Accept', 'اقبل التحدي');
  String get oldLink => _t('This duel comes from another version of the game. Update the game, or ask for a new link.', 'هذا التحدي من نسخة أخرى من اللعبة. حدّث اللعبة أو اطلب رابطًا جديدًا.');
  String get you => _t('You', 'أنت');
  String get friend => _t('Friend', 'صديقك');
  String get timeUp => _t('TIME!', 'انتهى الوقت!');
  String rivalFell(String name) => _t('${_by(name)} has fallen', 'سقط $name');
  String rivalStays(int n) => _t('${points(n)} to beat', 'اغلب ${points(n)}');
  String get duelWon => _t('YOU WIN!', 'فزت!');
  String get duelLost => _t('NEXT TIME', 'المرة الجاية لك');
  String get duelDraw => _t('A DRAW', 'تعادل');
  String get duelFirst => _t('YOUR ROAD IS READY', 'طريقك جاهز');
  String behind(int n) => _t('${points(n)} behind', 'الفرق ${points(n)}');
  String get sendNow => _t('Send it: whoever opens the link plays against you', 'أرسله: من يفتح الرابط يلعب ضدك');
  String get sendFriends => _t('Send to friends', 'أرسل لربعي');
  String get sendBack => _t('Send it back', 'رد عليه');
  String get nextTrainer => _t('Next trainer', 'المدرب التالي');
  String get linkCopied => _t('The link is copied: paste it in WhatsApp', 'نُسخ الرابط: الصقه في الواتساب');
  String duelMessage(int n) => ar ? 'رمال | تحدي 1 ضد 1 🏹\nجبت ${points(n)} في دقيقة ونص، تقدر تغلبني؟\nنفس الطريق ونفس السلاح، والعب من الرابط على طول:' : 'Rimal | 1 against 1 🏹\nI got ${points(n)} in 90 seconds. Can you beat me?\nThe same road and the same weapon, playable right from the link:';
  String duelReply(int mine, int theirs) => ar ? 'رمال | غلبتك 🏹\nأنا $mine وأنت $theirs. تقدر ترد؟' : 'Rimal | I beat you 🏹\n$mine to $theirs. Your turn:';
  String get newFrame => _t('A new frame!', 'إطار جديد!');
  String get newFace => _t('A new picture!', 'صورة جديدة!');
  String get profile => _t('My profile', 'ملفي');
  String get yourName => _t('Your name', 'اسمك');
  String get nameHint => _t('Your friends and the lists show it', 'يظهر لربعك وفي القوائم');
  String get frames => _t('Frames', 'الإطارات');
  String frameName(int f) => _t(const ['No frame', 'Royal shemagh', 'Rose silk', 'Arabic shal'][f], const ['بلا إطار', 'الشماغ الملكي', 'الحرير الوردي', 'الشال العربي'][f]);
  String frameHow(int f) => switch (f) { 1 => _t('Beat trainer 5', 'اغلب المدرب 5'), 2 => _t('7 gifts in a row', '7 هدايا متتالية'), 3 => _t('Beat trainer 10', 'اغلب المدرب 10'), _ => '' };
  String get faces => _t('Pictures', 'الصور');
  String get myFace => _t('Your picture', 'صورتك');
  String get tryFace => _t('How you would look', 'هكذا تظهر');
  String get heroFace => _t('Your hero', 'بطلك');
  String faceName(FaceDef f) => switch (f.id) {
        'fennec' => _t('Fennec', 'الفنك'),
        'camel' => _t('Camel', 'الجمل'),
        'saluki' => _t('Saluki', 'السلوقي'),
        'falcon' => _t('Falcon', 'الصقر'),
        'oryx' => _t('Oryx', 'المها'),
        'diver' => _t('Pearl diver', 'الغوّاص'),
        'incense' => _t('Incense trader', 'تاجر اللبان'),
        'smith' => _t('Smith', 'الحدّاد'),
        'horse' => _t('Arabian horse', 'الحصان العربي'),
        'leopard' => _t('Leopard', 'النمر العربي'),
        'golem' => _t('Sand giant', 'عملاق الرمال'),
        'captain' => _t('Captain', 'القبطان'),
        'wolf' => _t('Wolf', 'الذيب'),
        'sentinel' => _t('Shield guard', 'حارس الدرع'),
        'nightwalker' => _t('Night walker', 'ساري الليل'),
        'lion' => _t('Lion', 'الأسد'),
        'fan' => _t('Football fan', 'المشجّع'),
        'coffee' => _t('Coffee host', 'راعي الدلّة'),
        'gamer' => _t('Gamer', 'اللاعب المحترف'),
        'racer' => _t('Camel racer', 'راعي الهجن'),
        'dune' => _t('Dune driver', 'بطل الكثبان'),
        'driver' => _t('Race driver', 'سائق السباق'),
        'bisht' => _t('Black bisht', 'البشت الأسود'),
        'hawker' => _t('Falcon master', 'شيخ الصقّارين'),
        'royal' => _t('Royal bisht', 'البشت الملكي'),
        'stallion' => _t('Black stallion', 'الحصان الأدهم'),
        'astronaut' => _t('Astronaut', 'رائد الفضاء'),
        _ => _t('Golden knight', 'الفارس الذهبي'),
      };

  /// What brings a picture that gold cannot buy.
  String faceHow(FaceDef f) => switch (f.deed) {
        null => '',
        Deed.boss => afterBoss(eras[f.need].boss),
        Deed.trainer => _t('Beat trainer\u00A0${f.need}', 'اغلب المدرب\u00A0${f.need}'),
        Deed.stars => _t('Collect ${f.need} stars', 'اجمع ${count(f.need, 'نجمة واحدة', 'نجمتين', 'نجوم', 'نجمة', 'نجمة')}'),
        Deed.road => _t('Walk ${metres(f.need)} on the Endless Road', '${metres(f.need)} في الطريق بلا نهاية'),
      };
  String get facesHow => _t('A picture for your profile. The power stays the same.', 'صورة لملفك، والقوة تبقى كما هي.');
  String get duelsWon => _t('Duels won', 'تحديات فزت بها');
  String get medals => _t('Medals', 'الميداليات');
  String get challenge => _t('Challenge', 'تحدي');
  String get done => _t('Done', 'تم');

  // ---- the friends' lists ----

  String get week => _t('Week', 'الأسبوع');
  String get month => _t('Month', 'الشهر');
  String get weekAndMonth => _t('Week and month', 'الأسبوع والشهر');
  String get dayRoad => _t('Road of the day', 'طريق اليوم');
  String get weekRule => _t('Every day a new road, the same for all of you', 'كل يوم طريق جديد، نفسه لكل ربعك');
  String get monthRule => _t('The farthest on the Endless Road wins', 'الأبعد في الطريق بلا نهاية هو الأول');
  String tryOf(int n, int all) => _t('Try $n of $all', 'المحاولة $n من $all');
  String get practice => _t('Practice', 'تدريب');
  String get noTries => _t('No tries left. A new road tomorrow', 'انتهت محاولات اليوم. غدًا طريق جديد');
  String tryCounts(int n, int all) => _t('Try $n of $all counts. Leaving or restarting ends it, without points', 'المحاولة $n من $all محسوبة. الخروج أو الإعادة ينهيها بلا نقاط');
  String todayBest(int n) => _t('Today: $n', 'اليوم: $n');
  String get myBest => _t('Your best', 'أفضل رقم لك');
  String pass(String score, String name) => _t('$score to pass ${_by(name)}', 'باقي $score وتسبق $name');
  String passed(String name) => _t('You beat ${_by(name)} today!', 'سبقت $name اليوم!');
  String get onTop => _t('You are first. Keep your place!', 'أنت الأول، حافظ على مكانك!');
  String endsIn(int days) => days == 1 ? _t('Last day!', 'آخر يوم!') : _t('Ends in $days days', 'تنتهي القائمة بعد ${count(days, 'يوم', 'يومين', 'أيام', 'يومًا', 'يوم')}');
  String lastBest(String name, {required bool month}) => month ? _t('First last month: ${_by(name)}', 'الأول في الشهر الماضي: $name') : _t('First last week: ${_by(name)}', 'الأول في الأسبوع الماضي: $name');
  String get newBestToday => _t('YOUR BEST TODAY!', 'أفضل محاولة اليوم!');
  String get roadDone => _t('ROAD WALKED', 'أكملت الطريق');

  // One word for a list of friends. When the owner picks another («ديوانية»,
  // «مجلس», «شلة»), it changes here and nowhere else.
  String get newGroup => _t('New group', 'مجموعة جديدة');
  String get groupName => _t('Name of the group', 'اسم المجموعة');
  String get groupHow => _t('Send your link. Whoever opens it is in your list. The first ones win medals.', 'أرسل رابطك، ومن يفتحه يدخل معك في القائمة. الأوائل يأخذون ميداليات.');

  /// The name of his first group, which opens by itself when he adds a friend. At most 20 letters.
  String groupOf(String name) => _t('Team $name', 'ربع $name');
  String get compete => _t('Compete with friends', 'نافس ربعك');
  String get invite => _t('Invite', 'ادعُ ربعك');
  String get aloneHere => _t('Nobody else is here yet', 'لا أحد معك بعد');
  String get leaveGroup => _t('Leave this group', 'اخرج من المجموعة');
  String get forgetMe => _t('Delete my data from the lists', 'احذف بياناتي من القوائم');
  String get sure => _t('Sure? Tap again', 'متأكد؟ اضغط مرة ثانية');
  String takeOut(String name) => _t('Take ${_by(name)} out', 'أخرج $name');
  String get create => _t('Create', 'أنشئ');
  String get goOn => _t('Next', 'التالي');
  String get back => _t('Back', 'رجوع');
  String get offline => _t('No connection. Check your internet.', 'لا يوجد اتصال. تأكد من الإنترنت.');
  String get join => _t('Join', 'انضم');
  String joinTo(String owner) => owner.isEmpty ? _t('You are invited to a group', 'وصلتك دعوة إلى مجموعة') : _t('${_by(owner)} invites you to a group', '$owner يدعوك إلى مجموعة');
  String inIt(int n) => _t(n == 1 ? '1 player' : '$n players', count(n, 'لاعب واحد', 'لاعبان', 'لاعبين', 'لاعبًا', 'لاعب'));
  String groupMessage(String name) => ar ? 'رمال | ادخل «$name» ونتنافس 🏹\nكل يوم طريق جديد، ونشوف من الأول هالأسبوع:' : 'Rimal | Join "$name" and compete with us 🏹\nA new road every day. Who is first this week?';
  String trouble(Trouble t) => switch (t) {
        Trouble.offline => _t('No connection. This is the last list', 'لا يوجد اتصال. هذه آخر قائمة'),
        Trouble.old => _t('Update the game to compete', 'حدّث اللعبة حتى تنافس'),
        Trouble.full => _t('This group is full', 'هذه المجموعة مكتملة'),
        Trouble.tooMany => _t('You are in 5 groups already', 'أنت في 5 مجموعات، وهذا هو الحد'),
        Trouble.gone => _t('This group does not exist any more', 'هذه المجموعة لم تعد موجودة'),
        Trouble.busy => _t('Many players right now. Try again in a minute', 'اللاعبون كثيرون الآن. حاول بعد دقيقة'),
        Trouble.admin => _t('This page is only for the owner of the game', 'هذه الصفحة لصاحب اللعبة فقط'),
        Trouble.code => _t('This code is wrong, or it was used already', 'الرمز غير صحيح، أو استُخدم من قبل'),
        Trouble.out || Trouble.server => _t('It did not work. Try again later', 'لم ينجح ذلك. حاول لاحقًا'),
      };

  // ---- his progress on the server ----
  String get keepIt => _t('Save my progress', 'احفظ تقدمك');
  String get keepWhy => _t('New phone, or deleted the game? Everything comes back.', 'إذا غيّرت هاتفك أو حذفت اللعبة، يرجع لك كل شيء.');
  String get keepPrivate => _t('We do not keep your real name or your email.', 'لا نحفظ اسمك الحقيقي ولا بريدك.');
  String signWith(bool apple) => apple ? _t('Sign in with Apple', 'تسجيل الدخول باستخدام Apple') : _t('Sign in with Google', 'تسجيل الدخول باستخدام Google');
  String get kept => _t('Progress saved', 'تقدمك محفوظ');
  String keptWith(bool apple) => _t('Your progress is saved with your ${apple ? 'Apple' : 'Google'} account.', 'تقدمك محفوظ مع حسابك في ${apple ? 'Apple' : 'Google'}.');
  String get moment => _t('One moment…', 'لحظة…');
  String get signOut => _t('Sign out', 'تسجيل الخروج');
  String get othersOut => _t('Sign out my other phones', 'تسجيل الخروج من هواتفي الأخرى');
  String get deleteAccount => _t('Delete my account and data', 'احذف حسابي وبياناتي');
  String get whichOne => _t('Which progress do you want?', 'أي تقدم تكمل به؟');
  String get hereSaved => kIsWeb ? _t('In this browser', 'في هذا المتصفح') : _t('On this phone', 'على هذا الهاتف');
  String get thereSaved => _t('Saved in your account', 'المحفوظ في حسابك');
  String get goOnWithIt => _t('Go on with this', 'أكمل بهذا');
  String get otherGoes => _t('The other one is deleted.', 'التقدم الآخر يُحذف.');
  String keepTrouble(Trouble t) => switch (t) { Trouble.offline => offline, Trouble.old => _t('Update the game first', 'حدّث اللعبة أولًا'), _ => trouble(t) };

  /// The small window that offers to save what he has.
  String keepStars(int n) => _t('It is only on this device. Sign in, so that your ${starsOf(n)} are never lost.', 'تقدمك على هذا الجهاز فقط. سجّل دخولك حتى لا تضيع ${starsOf(n)} جمعتها.');
  String get notNow => _t('Later', 'لاحقًا');
  String get onlyHere => kIsWeb ? _t('All of this is in this browser only', 'كل هذا في هذا المتصفح فقط') : _t('All of this is on this phone only', 'كل هذا على هذا الهاتف فقط');
  String get metresLabel => _t('Metres', 'أمتار');
  String get noApple => _t('This phone has no Apple Account', 'هذا الهاتف ليس عليه حساب Apple');
  String get noAppleHow => _t("Add one in the phone's settings, then try again.", 'أضفه من إعدادات الهاتف، ثم حاول مرة ثانية.');
  String get noAppleGoogle => _t("Add one in the phone's settings, or sign in with Google.", 'أضفه من إعدادات الهاتف، أو ادخل بحساب Google.');
  String get keptHow => _t('On a new phone, sign in with the same account.', 'إذا غيّرت هاتفك، ادخل بالحساب نفسه.');
  String get lastSaved => _t('Last saved', 'آخر حفظ');
  String ago(Duration d) => d.inMinutes < 1
      ? _t('Just now', 'الآن')
      : d.inHours < 1
          ? _t('${d.inMinutes} min ago', 'قبل ${count(d.inMinutes, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة', 'دقيقة')}')
          : d.inDays < 1
              ? _t(d.inHours == 1 ? '1 hour ago' : '${d.inHours} hours ago', 'قبل ${count(d.inHours, 'ساعة', 'ساعتين', 'ساعات', 'ساعة', 'ساعة')}')
              : _t(d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago', 'قبل ${count(d.inDays, 'يوم', 'يومين', 'أيام', 'يومًا', 'يوم')}');

  // ---- the lists of the countries ----

  String get leaders => _t('Leaders', 'المتصدرون');
  String get worldTab => _t('World', 'العالم');
  String get landsTab => _t('Countries', 'الدول');
  String get myLand => _t('My country', 'دولتي');
  String landName(Land l) => ar ? l.ar : l.en;
  String starsOf(int n) => _t(n == 1 ? '1 star' : '$n stars', count(n, 'نجمة واحدة', 'نجمتان', 'نجوم', 'نجمة', 'نجمة'));
  String placeIn(int n, String land) => _t('Place $n in $land', 'المركز $n في $land');
  String placeShort(int n) => _t('Place $n', 'المركز $n');
  String get placeHere => _t('Your place in your country', 'مركزك في دولتك');
  String get placeWorld => _t('Your place in the world', 'مركزك في العالم');
  String get firstStar => _t('Win a star to be in the list', 'اكسب نجمة لتدخل القائمة');
  String get player => _t('Player', 'لاعب');
  /// The same words on every button that does it, so that he finds it: «ربعي», the lists, and the leaders.
  String get addFriend => _t('Add a friend', 'أضف صديقًا');
  String get pickLand => _t('Choose your country', 'اختر دولتك');
  String get pickLandToEnter => _t('Choose your country to be in the list', 'اختر دولتك لتدخل القائمة');
  String get whichLand => _t('Which country do you play for?', 'لأي دولة تلعب؟');
  String get landHow => _t('Your stars count for your country. Everybody in the list sees your name, your hero and your stars.', 'نجومك تُحسب لبلدك. كل من في القائمة يرى اسمك وبطلك ونجومك.');
  String get landRule => _t('Your stars count for it. You can change it once a month.', 'نجومك تُحسب لها، واسمك يظهر في قائمتها. يمكنك تغييرها مرة كل شهر.');
  String landLater(int days) => _t('You can change it in ${days == 1 ? '1 day' : '$days days'}.', 'يمكنك تغييرها بعد ${count(days, 'يوم', 'يومين', 'أيام', 'يومًا', 'يوم')}.');
  String get choose => _t('Choose', 'تمام');
  String get arabLands => _t('Arab countries', 'الدول العربية');
  String get otherLands => _t('Others', 'دول أخرى');
  String get findLand => _t('Search for a country', 'ابحث عن دولة');
  String firstOnes(String land) => _t('You are the first in $land', 'أنتم أول اللاعبين في $land');
  String needPlayers(String land, int n) => _t('With $n players, $land joins the countries.', 'عند $n لاعبًا تدخل $land قائمة الدول.');
  String get landsSoon => _t('A country is here as soon as it has 20 players. Yours could be the first.', 'تدخل الدولة هنا عندما يصير فيها 20 لاعبًا. دولتك قد تكون الأولى.');
  String get averageRule => _t('Average stars of the 20 best players of each country', 'متوسط نجوم أفضل 20 لاعبًا من كل دولة');
  String versus(String a, String b) => _t('$a against $b', '$a ضد $b');
  String get against2 => _t('vs', 'ضد');
  String get matchRule => _t('New stars of this week, of the 20 best players of each', 'نجوم هذا الأسبوع لأفضل 20 لاعبًا من كل دولة');
  String matchEnds(int days) => days <= 1 ? _t('Last day!', 'آخر يوم!') : _t('Ends in $days days', 'ينتهي التحدي بعد ${count(days, 'يوم', 'يومين', 'أيام', 'يومًا', 'يوم')}');
  String playFor(String land) => _t('Play for $land', 'العب ${land.startsWith('ال') ? 'لل${land.substring(2)}' : 'لـ$land'}');
  String get report => _t('Report', 'إبلاغ');
  String get reportSure => _t('Is the name bad? Tap again', 'الاسم سيئ؟ اضغط مرة ثانية');
  String get reported => _t('Hidden here. We will look at it', 'أخفينا الاسم عندك، وسنراجعه');
  String get hiddenHere => _t('Hidden on this phone', 'أخفينا الاسم في هاتفك');
  String get landMessage => ar ? 'رمال | العب معي واجمع النجوم لدولتنا 🏹' : 'Rimal | Play with me and collect stars for our country 🏹';
  String levelsWon(int n) => _t(n == 1 ? '1 level won' : '$n levels won', n == 0 ? 'لم تفز بمرحلة بعد' : 'فزت بـ${count(n, 'مرحلة واحدة', 'مرحلتين', 'مراحل', 'مرحلة', 'مرحلة')}');

  // ---- the shop ----

  String get shop => _t('Shop', 'المتجر');
  String get power => _t('Power', 'القوة');
  String stronger(int percent) => _t('+$percent% stronger', 'أقوى +$percent%');
  String armNow(int i) => _t('The mark on the bar is your weapon now: ${weaponName(i)}', 'العلامة على الخط هي سلاحك الآن: ${weaponName(i)}');
  String heroNow(int i) => _t('Your hero now: ${heroName(i)}', 'بطلك الآن: ${heroName(i)}');
  String get outfitsHow => _t('Note: outfits do not change the power.', 'ملاحظة: المظاهر لا تؤثر على القوة');

  /// Every outfit has a name of its own, after its colours: three for each hero, in the order of [heroes].
  String outfitName(int hero, int outfit) => [
        [_t('Son of the Desert', 'ابن الصحراء'), _t('Desert Night', 'ليل البادية'), _t('Desert Morning', 'صبح البادية')],
        [_t('Desert Spring', 'ربيع البر'), _t('Ghada Embers', 'جمر الغضا'), _t('Falcon Feathers', 'ريش الشاهين')],
        [_t('Deep Sea', 'البحر العميق'), _t('Harbour Sunset', 'غروب المرسى'), _t('Emerald Bay', 'خليج الزمرد')],
        [_t('Mountain Stone', 'حجر الجبل'), _t('Frozen Peak', 'صقيع القمة'), _t('Juniper Forest', 'غابة العرعر')],
        [_t('Red Dunes', 'كثبان حمراء'), _t('Starry Sky', 'سماء النجوم'), _t('Palm Oasis', 'واحة النخيل')],
        [_t('Arfaj Bloom', 'زهر العرفج'), _t('Wadi Rain', 'مطر الوادي'), _t('Desert Lavender', 'خزامى البر')],
        [_t('Sadu Threads', 'خيوط السدو'), _t('Ghaf Shade', 'ظل الغاف'), _t('Suhail Star', 'نجم سهيل')],
      ][hero][outfit];
  String get allYours => _t('You have everything here', 'كل ما هنا صار لك');
  String stepOf(int n, int all) => _t('Step $n/$all', 'الدرجة $n/$all');

  // ---- the gift ----

String inRow(int n) => _t('Days in a row: $n', 'أيام متتالية: $n');
  String get restDays => _t('Rest days', 'أيام راحة');
  String get restHow => _t('Miss a day and a rest day keeps your row. Every seventh gift brings one back.', 'إذا غبت يومًا، يوم الراحة يحفظ أيامك. وكل سابع هدية ترجع لك واحدًا.');
  String restUsed(int n) => _t(n == 1 ? 'A rest day kept your row' : '$n rest days kept your row', n == 1 ? 'يوم راحة حفظ أيامك' : 'يوما راحة حفظا أيامك');

  String get giftTitle => _t('Daily gift', 'هدية اليوم');
  String day(int n) => _t('Day $n', 'اليوم $n');
  String get claim => _t('Claim', 'استلم');
  String get claimed => _t('Come back tomorrow', 'عُد إلينا غدًا');
  String tomorrow(int n) => _t('Tomorrow: $n gold', 'غدًا: $n ذهب');
  String get giftMissed => _t('You missed a day, so the caravan starts again. Welcome back!', 'فاتك يوم، فبدأت القافلة من جديد. أهلًا بعودتك!');

  String get sound => _t('Sound', 'الصوت');
  String get vibration => _t('Vibration', 'الاهتزاز');
  String get aimLine => _t('Aim line', 'خط التصويب');
  String get language => _t('Language', 'اللغة');
  String get showTutorial => _t('Show the tutorial again', 'اعرض الشرح من جديد');
  String get theGame => _t('The game', 'اللعبة');
  String get accountHelp => _t('Account and help', 'الحساب والمساعدة');
  String get account => _t('My account', 'حسابي');
  String get isSaved => _t('Saved', 'محفوظ');
  String get notSaved => _t('Not saved', 'غير محفوظ');
  String get privacy => _t('Privacy', 'الخصوصية');
  String get writeUs => _t('Write to us', 'راسلنا');
  String get tutorialReset => _t('It will show on your next run', 'سيظهر في جولتك القادمة');
  String get reset => _t('Start the game from zero', 'ابدأ اللعبة من الصفر');
  String get resetSure => _t('Tap again to erase everything', 'اضغط مرة أخرى لمسح كل شيء');
  // ---- the page of the owner ----
  String get adminPage => _t('Control', 'التحكم');
  String get adminCode => _t('Admin code', 'رمز المدير');
  String get enter => _t('Enter', 'دخول');
  String get walkAhead => _t('Walks forward', 'يمشي للأمام');
  String get walkBack => _t('Walks back', 'يمشي للخلف');
  String get nowForAll => _t('Now for everybody', 'الآن عند الكل');
  String get setForAll => _t('Set it for everybody', 'طبّقه على الكل');
  String get tryIt => _t('Try it on my phone', 'جرّبه على جوالي');
  String get setHow => _t('Every open game changes within about two minutes', 'تتغير كل لعبة مفتوحة خلال دقيقتين تقريبًا');
  String get isSet => _t('Done. Everybody gets it now', 'تم. يصل الآن إلى الكل');
  String get playersToday => _t('Players today', 'لاعبو اليوم');
  String get newToday => _t('New today', 'جدد اليوم');
  String get thisMonth => _t('This month', 'هذا الشهر');
  String get last14 => _t('The last 14 days', 'آخر 14 يومًا');
  String get inLists => _t('In the lists', 'في القوائم');
  String get signedIn => _t('Signed in', 'سجّلوا الدخول');
  String get friendGroups => _t('Groups of friends', 'مجموعات الأصدقاء');
  String get versions => _t('Versions', 'النسخ');
  String get namesWait => _t('Reported names', 'أسماء عليها بلاغات');

  String get dev => _t('Dev mode (invincible)', 'وضع المطوّر (بلا خسارة)');
  String get devGold => _t('+5000 gold', '+5000 ذهب');
  String get devMax => _t('Max upgrades', 'أقصى التطويرات');
}

/// A large number in few signs, with three digits that count: "473K", "7.52M". It
/// is always rounded down, so it never promises more than there is.
String brief(int n) {
  if (n < 100000) return thousands(n);
  final (unit, sign) = n >= 1000000000000 ? (1000000000000, 'T') : (n >= 1000000000 ? (1000000000, 'B') : (n >= 1000000 ? (1000000, 'M') : (1000, 'K')));
  final digits = n >= unit * 100 ? 0 : (n >= unit * 10 ? 1 : 2), scale = const [1, 10, 100][digits];
  return '${(n ~/ (unit ~/ scale) / scale).toStringAsFixed(digits)}$sign';
}

String thousands(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
