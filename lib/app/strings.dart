import '../core/balance.dart';
import '../core/gear.dart';
import '../core/profile.dart';
import 'online.dart';

/// All text in the game, in English and Arabic.
class S {
  const S(this.ar);

  final bool ar;

  String _t(String en, String arabic) => ar ? arabic.replaceAllMapped(_number, (m) => '\u200E${m[0]}\u200E') : en;

  /// A number with its sign. Invisible marks around it keep "11%" from turning
  /// into "%11" inside Arabic text.
  static final _number = RegExp(r'[+-]?\d[\d.,]*[%×]?');

  /// Arabic nouns change with the number in front of them.
  static String count(int n, String one, String two, String few, String many, String hundred) {
    final r = n % 100;
    if (n == 1) return one;
    if (n == 2) return two;
    if (r >= 3 && r <= 10) return '$n $few';
    if (r >= 11) return '$n $many';
    return '$n $hundred';
  }

  String get version => _t('Rimal 2 v8', 'رمال 2 الإصدار 8');
  String get close => _t('Close', 'إغلاق');
  String get play => _t('PLAY', 'العب');
  String get newRun => _t('NEW RUN', 'جولة جديدة');
  String get resume => _t('Resume', 'متابعة');
  String get cont => _t('Continue', 'متابعة');
  String get missions => _t('Missions', 'المهام');
  String get gift => _t('Daily gift', 'هدية اليوم');
  String get settings => _t('Settings', 'الإعدادات');
  String get upgrades => _t('Upgrades', 'التطويرات');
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
        _ => _t('Sarawat Heights', 'قمم السروات'),
      };
  String eraNumber(int e) => _t('Era ${const ['I', 'II', 'III'][e]}', const ['العصر الأول', 'العصر الثاني', 'العصر الثالث'][e]);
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
  String everyWeapon(int weapon, int rate) => _t('Weapon Lv $weapon and Fire rate Lv $rate count for every weapon', 'مستوى السلاح $weapon وسرعة الرمي $rate يُحسبان لكل سلاح');

  String weaponName(int i) => [
        _t('Hunting bow', 'قوس الصيد'),
        _t('Recurve bow', 'القوس المعقوف'),
        _t('Horn bow', 'قوس القرون المركّب'),
        _t('Royal bow', 'القوس الملكي'),
        _t('Matchlock', 'بندقية الفتيل'),
        _t('Long musket', 'البندقية الطويلة'),
        _t('Silver scatter musket', 'البندقية الفضية'),
        _t('Ornate musket', 'البندقية المزخرفة'),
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
      ][i];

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
      ][i];

  String heroText(int i) => [
        _t('Calm and balanced', 'هادئ ومتوازن'),
        _t('His falcon strikes an enemy every 7 seconds', 'صقره ينقضّ على عدو كل 7 ثوانٍ'),
        _t('His net holds a near enemy every 9 seconds, and he earns +15% gold', 'شبكته تمسك عدوًّا قريبًا كل 9 ثوانٍ، ويكسب +15% ذهبًا'),
        _t('Starts with one Second Wind, but shoots 8% slower', 'يبدأ بنَفَس ثانٍ، لكن رميه أبطأ بنسبة 8%'),
        _t('His headshots do +0.6× damage', 'إصابته للرأس أقوى بمقدار 0.6×'),
      ][i];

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
        'crab' || 'baboon' => _t('It jumps! Shoot when it lands', 'يقفز! أصبه حين ينزل'),
        'ibex' || 'bear' || 'big_ibex' || 'big_bear' => _t('It stops, then charges. Shoot the head!', 'يتوقف ثم يهجم، أصب رأسه!'),
        'corsair' => _t('He runs straight at you', 'يركض نحوك مباشرة'),
        'marine' => _t('Slow, but strong', 'بطيء لكنه قوي'),
        'marine_s' || 'brute_s' || 'big_brute' => _t('A shield! Shoot over it, at the head', 'معه ترس! صوّب فوقه على الرأس'),
        'brute' => _t('Many hits, or a few to the head', 'يحتاج إصابات كثيرة، أو قليلة في الرأس'),
        'jackal' => _t('They come in groups', 'تأتي في جماعات'),
        'wolf' => _t('Very fast', 'سريع جدًا'),
        'golem' || 'chief' => _t('Shoot the boulders out of the air', 'أصب الصخور وهي في الهواء'),
        'captain' => _t('He calls his men again and again', 'ينادي رجاله مرة بعد مرة'),
        _ => '',
      };

  // ---- the enemy book ----

  String meetIn(String id, int level) => _t('Meet it in ${levelIn(level)}', '${const {'locust', 'kite', 'scorpion'}.contains(id) ? 'تلقاها' : 'تلقاه'} في ${levelIn(level)}');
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
  String get next => _t('Next level', 'المرحلة التالية');
  String get closest => _t('Closest', 'أقرب عدو');
  String almost(int p) => _t('Only $p% was left!', 'بقي $p% فقط!');
  String get levelBonus => _t('Level bonus', 'مكافأة المرحلة');
  String newEnemy(String id) => _t('New: ${enemyName(id)}', 'جديد: ${enemyName(id)}');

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
        _ => _t('Mountain Guard', 'حارس الجبل'),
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
        _ => _t('Iron', 'حديد'),
      };
  String gearWhere(int level) => _t('Win ${eraName(level ~/ 10)}, level ${level % 10 + 1}', 'اكسب ${eraName(level ~/ 10)}، المرحلة ${level % 10 + 1}');
  String step(int n) => _t('Step $n', 'الدرجة $n');
  String get improve => _t('Improve', 'طوّر');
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
  String get callMen => _t('To me, men!', 'إليّ يا رجال!');

  String get chooseTitle => _t('Choose a power', 'اختر قوة');
  String levelUp(int l) => _t('Power level $l', 'مستوى القوة $l');

  String get myPowers => _t('Your powers', 'قواك في هذه الجولة');
  String powerName(Power p) => switch (p) {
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

  String powerText(Power p) => switch (p) {
        Power.twin => _t('One more shot each time, fanned out', 'رمية إضافية كل مرة، تنتشر كالمروحة'),
        Power.pierce => _t('Shots pass through one more enemy', 'تخترق الرمية عدوًّا إضافيًّا'),
        Power.thorns => _t('Acacia thorns hurt for 3 more seconds', 'شوك السَّمُر يؤلم العدو 3 ثوانٍ إضافية'),
        Power.crit => _t('15% more of your hits are huge', '15% إضافية من إصاباتك ضربات هائلة'),
        Power.marksman => _t('Headshots do +0.5× damage', 'إصابة الرأس أقوى بمقدار 0.5×'),
        Power.quick => _t('Shoot 18% faster', 'رمي أسرع بنسبة 18%'),
        Power.sandstorm => _t('Enemies are 12% slower', 'الأعداء أبطأ بنسبة 12%'),
        Power.heavy => _t('Hits push enemies far back', 'الإصابة تدفع العدو بعيدًا'),
        Power.trade => _t('+30% gold', '+30% ذهب'),
        Power.eagle => _t('Aim line is 75% longer', 'خط التصويب أطول بنسبة 75%'),
        Power.wind => _t('Survive being overrun once', 'تنجو مرة واحدة إذا وصل إليك العدو'),
      };

  String streak(int n) => _t('$n× HEADSHOT STREAK!', '${count(n, 'رأس واحد', 'رأسان متتاليان', 'رؤوس متتالية', 'رأسًا متتاليًا', 'رأس متتالٍ')}!');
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
  String moreGold(int n, Upgrade u, int l) => _t('Only $n more gold for ${upgradeName(u)} Lv $l', 'ينقصك $n من الذهب لشراء ${upgradeName(u)} مستوى $l');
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
  String dailyMessage(String date, int m, String stars) => ar ? 'رمال 2 | تحدي اليوم $date\n$stars  قطعت ${count(m, 'مترًا واحدًا', 'مترين', 'أمتار', 'مترًا', 'متر')} 🏹\nهل تتخطاني؟' : 'Rimal 2 | Daily challenge $date\n$stars  I made it $m metres 🏹\nCan you beat me?';
  String roadMessage(int m) => ar ? 'رمال 2 | الطريق بلا نهاية\nقطعت ${count(m, 'مترًا واحدًا', 'مترين', 'أمتار', 'مترًا', 'متر')} 🏹\nهل تتخطاني؟' : 'Rimal 2 | Endless Road\nI made it $m metres 🏹\nCan you beat me?';
  String get records => _t('My records', 'أرقامي');
  String get roadShort => _t('Longest road', 'أطول طريق');
  String get starsLabel => _t('Stars', 'النجوم');
  String get bossesLabel => _t('Bosses', 'الزعماء');

  // ---- duels ----

  String get duel => _t('Duel a friend', 'تحدي ربعي');
  String get duelTitle => _t('1 against 1', '1 ضد 1');
  String get duelRule => _t('A minute and a half. The same road, the same weapon and the same strength for both. Most points win.', 'دقيقة ونصف. الطريق نفسه والسلاح نفسه والقوة نفسها للاثنين، والأكثر نقاطًا يفوز.');
  String get friends => _t('My friends', 'ربعي');
  String get friendsHow => _t('Play a road and send it. They play against you right from the link.', 'العب طريقًا وأرسله لربعك. يلعبون ضدك من الرابط مباشرة، بلا تحميل.');
  String get playAndSend => _t('Play and send', 'العب وأرسل');
  String get pasteLink => _t('Got a link? Paste it', 'وصلك تحدٍّ؟ الصق الرابط');
  String get noLink => _t('Copy the link first, then tap here', 'انسخ الرابط أولًا، ثم اضغط هنا');
  String get trainers => _t('Trainers', 'المدربون');
  String trainerOf(int n, int all) => _t('Trainer $n of $all, a computer player', 'المدرب $n من $all، لاعب كمبيوتر');
  static const _trainerNames = [('Salem', 'سالم'), ('Rashid', 'راشد'), ('Jassim', 'جاسم'), ('Khalfan', 'خلفان'), ('Mubarak', 'مبارك'), ('Ghanim', 'غانم'), ('Saif', 'سيف'), ('Nasser', 'ناصر'), ('Hamad', 'حمد'), ('Bu Fahad', 'بو فهد')];
  String trainerName(int n) => ar ? _trainerNames[n - 1].$2 : _trainerNames[n - 1].$1;
  String get trainersDone => _t('You beat every trainer', 'غلبت كل المدربين');
  String points(int n) => _t(n == 1 ? '1 point' : '$n points', count(n, 'نقطة واحدة', 'نقطتان', 'نقاط', 'نقطة', 'نقطة'));
  String toBeat(int n) => _t('To beat: ${points(n)}', 'اغلب ${points(n)}');
  String inviteFrom(String name) => name.isEmpty ? _t('A friend challenges you', 'واحد من ربعك يتحداك') : _t('$name challenges you', '$name يتحداك');
  String get accept => _t('Accept', 'اقبل التحدي');
  String get oldLink => _t('This duel comes from another version of the game. Update the game, or ask for a new link.', 'هذا التحدي من نسخة أخرى من اللعبة. حدّث اللعبة أو اطلب رابطًا جديدًا.');
  String get you => _t('You', 'أنت');
  String get friend => _t('Friend', 'صديقك');
  String get timeUp => _t('TIME!', 'انتهى الوقت!');
  String rivalFell(String name) => _t('$name has fallen', 'سقط $name');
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
  String duelMessage(int n) => ar ? 'رمال 2 | تحدي 1 ضد 1 🏹\nجبت ${points(n)} في دقيقة ونص، تقدر تغلبني؟\nنفس الطريق ونفس السلاح، والعب من الرابط على طول:' : 'Rimal 2 | 1 against 1 🏹\nI got ${points(n)} in 90 seconds. Can you beat me?\nThe same road and the same weapon, playable right from the link:';
  String duelReply(int mine, int theirs) => ar ? 'رمال 2 | غلبتك 🏹\nأنا $mine وأنت $theirs. تقدر ترد؟' : 'Rimal 2 | I beat you 🏹\n$mine to $theirs. Your turn:';
  String get newFrame => _t('A new frame!', 'إطار جديد!');
  String get profile => _t('My profile', 'ملفي');
  String get yourName => _t('Your name', 'اسمك');
  String get nameHint => _t('Your friends see it', 'يظهر لربعك');
  String get frames => _t('Frames', 'الإطارات');
  String frameName(int f) => _t(const ['No frame', 'Royal shemagh', 'Rose silk', 'Arabic shal'][f], const ['بلا إطار', 'الشماغ الملكي', 'الحرير الوردي', 'الشال العربي'][f]);
  String frameHow(int f) => switch (f) { 1 => _t('Beat trainer 5', 'اغلب المدرب 5'), 2 => _t('7 gifts in a row', '7 هدايا متتالية'), 3 => _t('Beat trainer 10', 'اغلب المدرب 10'), _ => '' };
  String get duelsWon => _t('Duels won', 'تحديات فزت بها');
  String get daysInRow => _t('Days in a row', 'أيام متتالية');
  String get done => _t('Done', 'تم');

  // ---- the friends' lists ----

  String get week => _t('Week', 'الأسبوع');
  String get month => _t('Month', 'الشهر');
  String get dayRoad => _t('Road of the day', 'طريق اليوم');
  String get dayHow => _t('90 seconds. The same road and weapon for all your friends.', 'دقيقة ونصف. الطريق نفسه والسلاح نفسه لكل ربعك.');
  String get weekRule => _t('Your best 5 days of the 7 add up', 'تُجمع أفضل 5 أيام من 7');
  String get monthRule => _t('The farthest you get this month, with your own weapon and upgrades', 'أبعد مسافة لك هذا الشهر، بسلاحك وترقياتك');
  String get thisMonth => _t('This month', 'هذا الشهر');
  String tryOf(int n, int all) => _t('Try $n of $all', 'المحاولة $n من $all');
  String get practice => _t('Practice', 'تدريب');
  String get noTries => _t('No tries left. A new road tomorrow', 'انتهت محاولات اليوم. غدًا طريق جديد');
  String tryCounts(int n, int all) => _t('Try $n of $all counts. Leaving or restarting ends it, without points', 'المحاولة $n من $all محسوبة. الخروج أو الإعادة ينهيها بلا نقاط');
  String todayBest(int n) => _t('Today: $n', 'اليوم: $n');
  String get myBest => _t('Your best', 'أفضل رقم لك');
  String walksWith(String name) => _t('Walks beside you: $name', 'يمشي معك: $name');
  String pass(String score, String name) => _t('$score to pass $name', 'باقي $score وتسبق $name');
  String passed(String name) => _t('You passed $name!', 'سبقت $name!');
  String get onTop => _t('You are first. Keep your place!', 'أنت الأول، حافظ على مكانك!');
  String endsIn(int days) => days == 1 ? _t('Last day!', 'آخر يوم!') : _t('A new list in $days days', 'قائمة جديدة بعد ${count(days, 'يوم', 'يومين', 'أيام', 'يومًا', 'يوم')}');
  String lastBest(String name, {required bool month}) => month ? _t('First last month: $name', 'الأول في الشهر الماضي: $name') : _t('First last week: $name', 'الأول في الأسبوع الماضي: $name');
  String get newBestToday => _t('YOUR BEST TODAY!', 'أفضل محاولة اليوم!');
  String get roadDone => _t('ROAD WALKED', 'أكملت الطريق');

  // One word for a list of friends. When the owner picks another («ديوانية»,
  // «مجلس», «شلة»), it changes here and nowhere else.
  String get newGroup => _t('New group', 'مجموعة جديدة');
  String get groupName => _t('Name of the group', 'اسم المجموعة');
  String get groupHow => _t('Make a group and send its link. The first three get a medal every week and every month.', 'افتح مجموعة وأرسل رابطها. للثلاثة الأوائل ميدالية كل أسبوع وكل شهر.');
  String get compete => _t('Compete with friends', 'نافس ربعك');
  String get invite => _t('Invite', 'ادعُ ربعك');
  String get aloneHere => _t('Nobody else is here yet. Send the link to your friends.', 'لا أحد معك بعد. أرسل الرابط لربعك.');
  String get leaveGroup => _t('Leave this group', 'اخرج من المجموعة');
  String get forgetMe => _t('Delete my data from the lists', 'احذف بياناتي من القوائم');
  String get sure => _t('Sure? Tap again', 'متأكد؟ اضغط مرة ثانية');
  String takeOut(String name) => _t('Take $name out', 'أخرج $name');
  String get create => _t('Create', 'أنشئ');
  String get goOn => _t('Next', 'التالي');
  String get back => _t('Back', 'رجوع');
  String get offline => _t('No connection. Check your internet.', 'لا يوجد اتصال. تأكد من الإنترنت.');
  String get join => _t('Join', 'انضم');
  String joinTo(String owner) => owner.isEmpty ? _t('You are invited to a group', 'وصلتك دعوة إلى مجموعة') : _t('$owner invites you to a group', '$owner يدعوك إلى مجموعة');
  String inIt(int n) => _t(n == 1 ? '1 player' : '$n players', count(n, 'لاعب واحد', 'لاعبان', 'لاعبين', 'لاعبًا', 'لاعب'));
  String groupMessage(String name) => ar ? 'رمال 2 | ادخل «$name» ونتنافس 🏹\nكل يوم طريق جديد، ونشوف من الأول هالأسبوع:' : 'Rimal 2 | Join "$name" and compete with us 🏹\nA new road every day. Who is first this week?';
  String trouble(Trouble t) => switch (t) {
        Trouble.offline => _t('No connection. This is the last list', 'لا يوجد اتصال. هذه آخر قائمة'),
        Trouble.old => _t('Update the game to compete', 'حدّث اللعبة حتى تنافس'),
        Trouble.full => _t('This group is full', 'هذه المجموعة مكتملة'),
        Trouble.tooMany => _t('You are in 5 groups already', 'أنت في 5 مجموعات، وهذا هو الحد'),
        Trouble.gone => _t('This group does not exist any more', 'هذه المجموعة لم تعد موجودة'),
        Trouble.server => _t('It did not work. Try again later', 'لم ينجح ذلك. حاول لاحقًا'),
      };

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
  String get showTutorial => _t('Show the tutorial again', 'عرض الشرح مرة أخرى');
  String get tutorialReset => _t('It will show on your next run', 'سيظهر في جولتك القادمة');
  String get reset => _t('Reset all progress', 'مسح كل التقدم');
  String get resetSure => _t('Tap again to erase everything', 'اضغط مرة أخرى لمسح كل شيء');
  String get dev => _t('Dev mode (invincible)', 'وضع المطوّر (بلا خسارة)');
  String get devGold => _t('+5000 gold', '+5000 ذهب');
  String get devMax => _t('Max upgrades', 'أقصى التطويرات');
}
