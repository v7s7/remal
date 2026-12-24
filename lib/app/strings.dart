import '../core/balance.dart';
import '../core/profile.dart';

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

  String get version => _t('Rimal 2 v7', 'رمال 2 الإصدار 7');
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
  String get locked => _t('Beat the Sand Golem to open', 'اهزم عملاق الرمال لتفتحها');
  String best(int p) => _t('Best: $p%', 'أفضل مسافة: $p%');
  String get bestMark => _t('BEST', 'الأفضل');
  String continueRun(int era, int p) => _t('Continue: ${eraName(era)} $p%', 'متابعة: ${eraName(era)} $p%');

  String eraName(int e) => switch (e) {
        0 => _t('Desert Raids', 'غارات الصحراء'),
        _ => _t('The Pearl Coast', 'ساحل اللؤلؤ'),
      };
  String eraNumber(int e) => _t('Era ${e == 0 ? 'I' : 'II'}', e == 0 ? 'العصر الأول' : 'العصر الثاني');

  String upgradeName(Upgrade u) => switch (u) {
        Upgrade.weapon => _t('Weapon', 'السلاح'),
        Upgrade.rate => _t('Fire rate', 'سرعة الرمي'),
        Upgrade.income => _t('Income', 'الدخل'),
      };

  String weaponName(Weapon w, int look) => w == Weapon.bow
      ? [_t('Hunting bow', 'قوس الصيد'), _t('Recurve bow', 'القوس المعقوف'), _t('Horn composite bow', 'قوس القرون المركّب'), _t('Royal gilded bow', 'القوس الملكي المذهّب')][look]
      : [_t('Matchlock', 'بندقية الفتيل'), _t('Long musket', 'البندقية الطويلة'), _t('Silver-inlaid musket', 'البندقية المطعّمة بالفضة'), _t('Golden musket', 'البندقية الذهبية')][look];
  String get newLook => _t('NEW WEAPON!', 'سلاح جديد!');

  String enemyName(String id) => switch (id) {
        'golem' => _t('Sand Golem', 'عملاق الرمال'),
        'captain' => _t('Corsair Captain', 'قبطان القراصنة'),
        'scorpion' => _t('Scorpion', 'العقرب'),
        'hyena' => _t('Hyena', 'الضبع'),
        'ibex' => _t('Ibex', 'الوعل'),
        'kite' => _t('Kite', 'الحدأة'),
        'corsair' => _t('Corsair', 'القرصان'),
        'marine' => _t('Marine', 'البحّار'),
        'brute' => _t('Brute', 'الجبّار'),
        _ => _t('Crow', 'الغراب'),
      };
  String get bossGoal => _t('Defeat it to win the era', 'اهزمه لتفوز بالعصر');

  String get chooseTitle => _t('Choose a power', 'اختر قوة');
  String levelUp(int l) => _t('Power level $l', 'مستوى القوة $l');

  String powerName(Power p) => switch (p) {
        Power.twin => _t('Twin Shot', 'الرمية المزدوجة'),
        Power.pierce => _t('Piercing', 'الاختراق'),
        Power.burn => _t('Burning Tips', 'رؤوس مشتعلة'),
        Power.crit => _t('Keen Eye', 'العين الثاقبة'),
        Power.marksman => _t('Marksman', 'القنّاص'),
        Power.quick => _t('Quick Hands', 'الأيدي السريعة'),
        Power.sandstorm => _t('Sandstorm', 'العاصفة الرملية'),
        Power.heavy => _t('Heavy Shot', 'الضربة الثقيلة'),
        Power.luck => _t("Merchant's Luck", 'حظ التاجر'),
        Power.eagle => _t('Eagle Eye', 'عين الصقر'),
        Power.wind => _t('Second Wind', 'النَّفَس الثاني'),
      };

  String powerText(Power p) => switch (p) {
        Power.twin => _t('One more shot each time, fanned out', 'رمية إضافية كل مرة، تنتشر كالمروحة'),
        Power.pierce => _t('Shots pass through one more enemy', 'تخترق الرمية عدوًّا إضافيًّا'),
        Power.burn => _t('Sets enemies on fire for 3 seconds', 'تشعل النار في العدو 3 ثوانٍ'),
        Power.crit => _t('+15% chance of a huge hit', '+15% فرصة ضربة هائلة'),
        Power.marksman => _t('Headshots do +0.5× damage', 'إصابة الرأس أقوى بمقدار 0.5×'),
        Power.quick => _t('Shoot 18% faster', 'رمي أسرع بنسبة 18%'),
        Power.sandstorm => _t('Enemies are 12% slower', 'الأعداء أبطأ بنسبة 12%'),
        Power.heavy => _t('Hits push enemies far back', 'الإصابة تدفع العدو بعيدًا'),
        Power.luck => _t('+30% gold', '+30% ذهب'),
        Power.eagle => _t('Aim line is 75% longer', 'خط التصويب أطول بنسبة 75%'),
        Power.wind => _t('Survive being overrun once', 'تنجو مرة واحدة إذا وصل إليك العدو'),
      };

  String streak(int n) => _t('$n× HEADSHOT STREAK!', '$n رؤوس متتالية!');
  String get newBest => _t('NEW BEST!', 'رقم قياسي جديد!');
  String get jackpot => _t('JACKPOT!', 'الكنز الأكبر!');
  String get secondWind => _t('SECOND WIND!', 'النَّفَس الثاني!');
  String get aim => _t('Aim!', 'صوّب!');

  String get tutorial => _t('Slide up and down anywhere to aim', 'حرّك إصبعك لأعلى ولأسفل في أي مكان للتصويب');
  String get tutorialHead => _t('Aim for the head: double damage!', 'صوّب على الرأس: ضرر مضاعف!');

  String get paused => _t('Paused', 'إيقاف مؤقت');
  String get restart => _t('Restart run', 'إعادة الجولة');
  String get home => _t('Home', 'الرئيسية');

  String get victory => _t('Victory!', 'النصر!');
  String get winBonus => _t('Victory bonus', 'مكافأة النصر');
  String get lossBonus => _t('Consolation', 'جائزة ترضية');
  String get distance => _t('Distance', 'المسافة');
  String get kills => _t('Kills', 'القتلى');
  String get headshots => _t('Headshots', 'إصابات الرأس');
  String get bestStreak => _t('Best streak', 'أفضل سلسلة');
  String shortOfBest(int p) => _t('Only $p% short of your best!', 'كنت على بُعد $p% فقط من أفضل نتيجة!');
  String bossLeft(String id, int p) => _t('The ${enemyName(id)} had only $p% health left!', 'لم يبقَ لدى ${enemyName(id)} سوى $p% من صحته!');
  String canAfford(Upgrade u, int l) => _t('You can afford ${upgradeName(u)} Lv $l now!', 'يمكنك الآن شراء ${upgradeName(u)} مستوى $l!');
  String moreGold(int n, Upgrade u, int l) => _t('Only $n more gold for ${upgradeName(u)} Lv $l', 'بقي $n ذهب فقط لشراء ${upgradeName(u)} مستوى $l');
  String get missionDone => _t('Mission complete!', 'اكتملت المهمة!');

  String mission(MissionKind k, int n) => switch (k) {
        MissionKind.kills => _t('Defeat $n enemies', 'اهزم ${count(n, 'عدوًّا واحدًا', 'عدوّين', 'أعداء', 'عدوًّا', 'عدو')}'),
        MissionKind.headshots => _t('Land $n headshots', 'أصب ${count(n, 'رأسًا واحدًا', 'رأسين', 'رؤوس', 'رأسًا', 'رأس')}'),
        MissionKind.streak => _t('Reach a $n× headshot streak', 'أصب ${count(n, 'رأسًا', 'رأسين متتاليين', 'رؤوس متتالية', 'رأسًا على التوالي', 'رأس على التوالي')}'),
        MissionKind.distance => _t('Reach $n% of the way', 'اقطع $n% من الطريق'),
        MissionKind.bosses => _t(n == 1 ? 'Defeat a boss' : 'Defeat $n bosses', 'اهزم ${count(n, 'زعيمًا واحدًا', 'زعيمين', 'زعماء', 'زعيمًا', 'زعيم')}'),
        MissionKind.power => _t('Reach power level $n', 'صِل إلى مستوى القوة $n'),
      };

  String get giftTitle => _t('Daily caravan', 'قافلة اليوم');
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
