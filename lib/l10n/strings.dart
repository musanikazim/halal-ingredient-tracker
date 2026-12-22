import 'package:flutter/widgets.dart';

import '../core/models.dart';
import '../lookup/lookup_service.dart';

/// Every text of the interface, in English and Urdu side by side.
///
/// Ingredient explanations come from the database and are in English only.
class Strings {
  const Strings(this.isUrdu);

  final bool isUrdu;

  static const locales = [Locale('en'), Locale('ur')];

  static Strings of(BuildContext context) =>
      Strings(Localizations.localeOf(context).languageCode == 'ur');

  String _(String en, String ur) => isUrdu ? ur : en;

  // General.
  String get appName => _('Halal Ingredient Checker', 'حلال اجزاء چیکر');
  String get otherLanguage => _('اردو', 'English');
  String get tryAgain => _('Try again', 'دوبارہ کوشش کریں');
  String get databaseErrorTitle => _(
    'The ingredient database could not be opened',
    'اجزاء کا ڈیٹا بیس نہیں کھل سکا',
  );
  String get databaseError => _(
    'Free some storage space, then try again. If that does not help, '
        'reinstall the app.',
    'فون میں کچھ جگہ خالی کریں اور دوبارہ کوشش کریں۔ پھر بھی نہ کھلے تو ایپ '
        'دوبارہ انسٹال کریں۔',
  );

  // Home.
  String get tagline => _(
    'Check the ingredients on a food label. Works offline.',
    'کھانے کی چیزوں کے لیبل پر لکھے اجزاء جانچیں۔ انٹرنیٹ کے بغیر بھی چلتی ہے۔',
  );
  String get scan => _('Scan ingredients', 'اجزاء اسکین کریں');
  String get enterManually => _('Enter manually', 'خود لکھیں');
  String get notCertification => _(
    'This app checks ingredient names. It does not certify products and it is '
        'not a fatwa.',
    'یہ ایپ صرف اجزاء کے نام جانچتی ہے۔ یہ نہ حلال سرٹیفکیٹ ہے اور نہ فتویٰ۔',
  );

  String status(HalalStatus s) => switch (s) {
    HalalStatus.halal => _('Halal', 'حلال'),
    HalalStatus.haram => _('Haram', 'حرام'),
    HalalStatus.mashbooh => _('Mashbooh', 'مشتبہ'),
    HalalStatus.unknown => _('Unknown', 'نامعلوم'),
  };

  String statusMeaning(HalalStatus s) => switch (s) {
    HalalStatus.halal => _(
      'Permitted by the sources cited',
      'دیے گئے حوالوں کے مطابق جائز',
    ),
    HalalStatus.haram => _('Forbidden', 'ممنوع'),
    HalalStatus.mashbooh => _(
      'Doubtful: depends on the source or process',
      'شک والا: ماخذ یا بنانے کے طریقے پر منحصر',
    ),
    HalalStatus.unknown => _(
      'No reliable ruling found',
      'کوئی قابلِ اعتماد حکم نہیں ملا',
    ),
  };

  String risk(Risk r) => switch (r) {
    Risk.high => _('high risk', 'زیادہ خطرہ'),
    Risk.low => _('low risk', 'کم خطرہ'),
  };

  String statusWithRisk(HalalStatus s, Risk? r) =>
      r == null ? status(s) : '${status(s)}${_(', ', '، ')}${risk(r)}';

  String riskMeaning(Risk r) => switch (r) {
    Risk.high => _(
      'High risk: it may itself be haram, or contain something haram.',
      'زیادہ خطرہ: یہ جزو خود حرام ہو سکتا ہے یا اس میں کوئی حرام چیز ہو سکتی '
          'ہے۔',
    ),
    Risk.low => _(
      'Low risk: the doubt is about how it was made, or no haram source is '
          'named. It is still not cleared as halal.',
      'کم خطرہ: شک صرف بنانے کے طریقے پر ہے، یا کسی حرام ماخذ کا ذکر نہیں ملا۔ '
          'پھر بھی اسے حلال قرار نہیں دیا گیا۔',
    ),
  };

  // Browse.
  String get browse => _('Browse ingredients', 'اجزاء کی فہرست دیکھیں');
  String get searchHint =>
      _('Name or E-number, in English', 'انگریزی نام یا E نمبر');
  String get browseNote => _(
    'Not listed here does not mean halal.',
    'کسی چیز کا اس فہرست میں نہ ہونا اس کے حلال ہونے کی دلیل نہیں۔',
  );
  String get all => _('All', 'سب');
  String found(int n) =>
      _(n == 1 ? '1 ingredient' : '$n ingredients', 'اجزاء: $n');

  // Manual entry.
  String get enterTitle => _('Enter ingredients', 'اجزاء لکھیں');
  String get enterHint => _(
    'Type or paste the list in English.\nExample: sugar, gelatin, E471',
    'فہرست انگریزی میں لکھیں یا پیسٹ کریں۔\nمثال: sugar, gelatin, E471',
  );
  String get enterEmpty =>
      _('Enter at least one ingredient.', 'کم از کم ایک جزو لکھیں۔');
  String get next => _('Continue', 'آگے بڑھیں');

  // Review.
  String get reviewTitle => _('Review ingredients', 'اجزاء کی تصدیق کریں');
  String get reviewHelp => _(
    'Compare this list with the label. Correct anything that is wrong or '
        'missing.',
    'اس فہرست کو لیبل سے ملائیں۔ جو غلط ہو یا رہ گیا ہو اسے درست کریں۔',
  );
  String get editText => _('Edit the scanned text', 'اسکین شدہ متن درست کریں');
  String get remove => _('Remove', 'ہٹائیں');
  String get add => _('Add ingredient', 'جزو شامل کریں');
  String get addFirst => _(
    'Add at least one ingredient first.',
    'پہلے کم از کم ایک جزو شامل کریں۔',
  );
  String get ignored => _(
    'Not checked, because it comes after the ingredient list:',
    'یہ متن نہیں جانچا گیا، کیونکہ یہ اجزاء کی فہرست کے بعد ہے:',
  );
  String get check => _('Check ingredients', 'اجزاء جانچیں');

  // Camera.
  String get cameraProblemTitle =>
      _('Camera not available', 'کیمرا دستیاب نہیں');
  String get cameraDenied => _(
    'Camera access is off. Allow it for this app in your phone\'s settings, or '
        'enter the ingredients manually.',
    'کیمرے کی اجازت بند ہے۔ فون کی سیٹنگز میں اس ایپ کو اجازت دیں، یا اجزاء خود '
        'لکھیں۔',
  );
  String get cameraFailed => _(
    'The camera could not start. You can enter the ingredients manually.',
    'کیمرا نہیں چل سکا۔ آپ اجزاء خود لکھ سکتے ہیں۔',
  );
  String get lightOn => _('Turn light on', 'لائٹ جلائیں');
  String get lightOff => _('Turn light off', 'لائٹ بند کریں');
  String get noLight =>
      _('This camera has no light.', 'اس کیمرے میں لائٹ نہیں ہے۔');
  String get cameraHelp => _(
    'Fill the screen with the ingredient list. Keep it flat and in focus.',
    'اسکرین کو اجزاء کی فہرست سے بھریں۔ لیبل سیدھا اور صاف نظر آنا چاہیے۔',
  );
  String get reading => _('Reading the text…', 'متن پڑھا جا رہا ہے…');
  String get takePhoto => _('Take photo', 'تصویر لیں');
  String get noText => _(
    'No text found. Move closer, hold still and try again.',
    'کوئی متن نہیں ملا۔ قریب جائیں، فون سیدھا رکھیں اور دوبارہ کوشش کریں۔',
  );
  String get photoFailed => _(
    'The photo could not be read. Try again.',
    'تصویر نہیں پڑھی جا سکی۔ دوبارہ کوشش کریں۔',
  );

  // Results.
  String get resultsTitle => _('Results', 'نتیجہ');
  String get scanAgain => _('Scan again', 'دوبارہ اسکین کریں');

  String summary(ProductAssessment p) => switch (p.status) {
    HalalStatus.halal => _(
      'Every ingredient on this list is assessed as halal.',
      'اس فہرست کا ہر جزو حلال پایا گیا۔',
    ),
    HalalStatus.haram => _(
      'At least one ingredient is haram.',
      'کم از کم ایک جزو حرام ہے۔',
    ),
    HalalStatus.mashbooh => switch (p.risk) {
      Risk.high => _(
        'At least one ingredient may itself be haram. Avoid this product '
            'unless it has a halal certificate or the manufacturer confirms '
            'the source.',
        'کم از کم ایک جزو خود حرام ہو سکتا ہے۔ جب تک حلال سرٹیفکیٹ نہ ہو یا '
            'کمپنی ماخذ کی تصدیق نہ کرے، اس سے بچیں۔',
      ),
      Risk.low => _(
        'The doubts are only about how ingredients were made. That is still '
            'not the same as halal.',
        'شک صرف اجزاء کے بنانے کے طریقے پر ہے۔ پھر بھی اسے حلال نہیں کہا جا '
            'سکتا۔',
      ),
      null => _(
        'Some ingredients are doubtful and some are unknown, so the risk '
            'cannot be rated.',
        'کچھ اجزاء مشتبہ ہیں اور کچھ نامعلوم، اس لیے خطرے کا اندازہ نہیں لگایا '
            'جا سکتا۔',
      ),
    },
    HalalStatus.unknown => _(
      'At least one ingredient has no reliable ruling here, so the product '
          'cannot be called halal.',
      'کم از کم ایک جزو کا کوئی قابلِ اعتماد حکم نہیں ملا، اس لیے اسے حلال نہیں '
          'کہا جا سکتا۔',
    ),
  };

  /// "3 Halal, 1 Mashbooh, high risk" would be ambiguous, so risks are joined
  /// with a colon: "Mashbooh: 1 high risk, 2 low risk".
  String counts(ProductAssessment p) => [
    for (final s in [HalalStatus.haram, HalalStatus.unknown, HalalStatus.halal])
      if (p.count(s) > 0) '${p.count(s)} ${status(s)}',
    if (p.count(HalalStatus.mashbooh) > 0)
      '${status(HalalStatus.mashbooh)}: ${[for (final r in Risk.values)
        if (p.countRisk(r) > 0) '${p.countRisk(r)} ${risk(r)}'].join(_(', ', '، '))}',
  ].join(' · ');

  String get disclaimer => _(
    'This is an ingredient check, not a halal certificate. It cannot see hidden '
        'processing aids or cross-contamination.',
    'یہ صرف اجزاء کی جانچ ہے، حلال سرٹیفکیٹ نہیں۔ بنانے میں استعمال ہونے والی '
        'پوشیدہ چیزیں یا ملاوٹ اس سے معلوم نہیں ہوتی۔',
  );

  /// The main text of an ingredient card.
  String explain(IngredientResult item) {
    final suggestion = item.suggestion;
    if (suggestion != null) {
      return _(
        'Not recognised. Did the label say "${suggestion.name}"? Correct the '
            'spelling and check again.',
        'یہ نام نہیں پہچانا گیا۔ کیا لیبل پر "${suggestion.name}" لکھا تھا؟ '
            'املا درست کر کے دوبارہ جانچیں۔',
      );
    }
    final record = item.record;
    if (record == null) {
      return _(
        'This ingredient is not in the offline database, so its status cannot '
            'be given.',
        'یہ جزو آف لائن ڈیٹا بیس میں نہیں ہے، اس لیے اس کا حکم نہیں بتایا جا '
            'سکتا۔',
      );
    }
    if (!isUrdu) return item.explanation;
    return switch (item.status) {
      HalalStatus.halal => 'دیے گئے حوالوں کے مطابق یہ حلال ہے۔',
      HalalStatus.haram => 'دیے گئے حوالوں کے مطابق یہ حرام ہے۔',
      HalalStatus.mashbooh => _reasonUrdu(record.concern),
      HalalStatus.unknown =>
        'ایپ اس جزو کو پہچانتی ہے، لیکن اس کے کسی حوالے میں اس کا حکم نہیں ملا۔',
    };
  }

  static String _reasonUrdu(Concern? concern) => switch (concern) {
    Concern.gelatin =>
      'یہ اکثر سور سے بنتا ہے۔ جب تک حلال سرٹیفکیٹ نہ ہو، اس سے بچیں۔',
    Concern.slaughter =>
      'یہ صرف اس صورت میں حلال ہے کہ جانور حلال ہو اور شرعی طریقے سے ذبح کیا '
          'گیا ہو۔ لیبل سے یہ معلوم نہیں ہوتا۔',
    Concern.animal =>
      'یہ پودوں سے بھی بن سکتا ہے اور جانوروں سے بھی، جن میں سور بھی شامل ہے۔ '
          'لیبل ماخذ نہیں بتاتا۔',
    Concern.rennet =>
      'اس کی تیاری میں رینٹ یا دوسرے انزائم استعمال ہوتے ہیں، جو غیر شرعی طور '
          'پر ذبح کیے گئے جانور سے ہو سکتے ہیں۔',
    Concern.khamr => 'اس میں الکحل ہو سکتی ہے، یا یہ شراب سے بنا ہو سکتا ہے۔',
    Concern.disputed =>
      'اس پر حلال اداروں کا اختلاف ہے: بعض اسے جائز کہتے ہیں اور بعض نہیں۔',
    Concern.mixture =>
      'یہ کئی چیزوں کا مرکب ہے، اور لیبل پر ان سب کے نام نہیں ہوتے۔',
    Concern.fermentation =>
      'یہ عموماً جراثیم یا خمیر کی مدد سے بنتا ہے۔ جس چیز پر انہیں پالا گیا، وہ '
          'لیبل پر نہیں لکھی ہوتی۔',
    Concern.enzyme =>
      'اس کی تیاری میں انزائم استعمال ہوتے ہیں، جن کا ماخذ لیبل پر نہیں ہوتا۔',
    Concern.carrier =>
      'اس کے ساتھ استعمال ہونے والا محلول یا کوٹنگ لیبل پر نہیں لکھی ہوتی۔',
    Concern.condition =>
      'یہ بنیادی طور پر حلال ہے، لیکن ایک ادارے نے اس کی تیاری کے بارے میں شرط '
          'رکھی ہے، جو لیبل سے معلوم نہیں ہوتی۔',
    Concern.listed =>
      'ایک حلال ادارے نے اسے مشتبہ فہرست میں رکھا ہے، لیکن کسی حرام ماخذ کا ذکر '
          'نہیں کیا۔',
    null => 'اس کا ماخذ یا بنانے کا طریقہ معلوم نہیں۔',
  };

  String get englishDetail => 'تفصیل (انگریزی میں)';
  String get whatToCheck => _('What to check', 'کیا دیکھیں');

  String advice(Concern c) => switch (c) {
    Concern.gelatin => _(
      'Look for a halal logo, or for "fish gelatin". Without one of '
          'these, avoid it.',
      'حلال کا نشان، یا "fish gelatin" کے الفاظ تلاش کریں۔ '
          'ان میں سے کچھ نہ ہو تو اس سے بچیں۔',
    ),
    Concern.slaughter => _(
      'Look for a halal logo. The slaughter is never shown in the ingredient '
          'list.',
      'حلال کا نشان دیکھیں۔ ذبح کا طریقہ اجزاء کی فہرست میں کبھی نہیں لکھا '
          'ہوتا۔',
    ),
    Concern.animal => _(
      'Look for a halal logo, or words such as "vegetable origin", "plant '
          'based" or "suitable for vegetarians".',
      'حلال کا نشان، یا "vegetable origin"، "plant based" یا "suitable for '
          'vegetarians" جیسے الفاظ تلاش کریں۔',
    ),
    Concern.rennet => _(
      'Look for a halal logo, or for "microbial rennet" or "vegetarian '
          'rennet".',
      'حلال کا نشان، یا "microbial rennet" یا "vegetarian rennet" کے الفاظ '
          'تلاش کریں۔',
    ),
    Concern.khamr => _(
      'Look for a halal logo. The amount of alcohol, or how the wine was '
          'converted, is not shown in the list.',
      'حلال کا نشان دیکھیں۔ الکحل کی مقدار، یا شراب کیسے تبدیل ہوئی، یہ فہرست '
          'میں نہیں لکھا ہوتا۔',
    ),
    Concern.disputed => _(
      'Look for a halal logo from a certifier you trust, or ask your own '
          'scholar.',
      'کسی ایسے ادارے کا حلال نشان دیکھیں جس پر آپ کو اعتماد ہو، یا اپنے عالم '
          'سے پوچھیں۔',
    ),
    Concern.mixture => _(
      'Look for a halal logo. Also check any sub-ingredients listed in '
          'brackets.',
      'حلال کا نشان دیکھیں۔ قوسین میں لکھے ذیلی اجزاء بھی جانچیں۔',
    ),
    Concern.fermentation => _(
      'A halal logo settles this. Otherwise ask what the microbes were grown '
          'on.',
      'حلال کا نشان ہو تو شک ختم ہو جاتا ہے۔ ورنہ پوچھیں کہ جراثیم کس چیز پر '
          'پالے گئے۔',
    ),
    Concern.enzyme => _(
      'A halal logo settles this. Otherwise ask where the enzymes come from.',
      'حلال کا نشان ہو تو شک ختم ہو جاتا ہے۔ ورنہ پوچھیں کہ انزائم کہاں سے آئے۔',
    ),
    Concern.carrier => _(
      'A halal logo settles this. Otherwise ask which solvent, carrier or '
          'coating is used.',
      'حلال کا نشان ہو تو شک ختم ہو جاتا ہے۔ ورنہ پوچھیں کہ کون سا محلول یا '
          'کوٹنگ استعمال ہوئی۔',
    ),
    Concern.condition => _(
      'A halal logo settles this. Otherwise ask whether anything from animals '
          'is used to make it.',
      'حلال کا نشان ہو تو شک ختم ہو جاتا ہے۔ ورنہ پوچھیں کہ بنانے میں کوئی '
          'حیوانی چیز تو استعمال نہیں ہوئی۔',
    ),
    Concern.listed => _(
      'A halal logo settles this. Otherwise ask what it is made from.',
      'حلال کا نشان ہو تو شک ختم ہو جاتا ہے۔ ورنہ پوچھیں کہ یہ کس چیز سے بنا '
          'ہے۔',
    ),
  };

  /// The question to send to a manufacturer about [name].
  String question(Concern c, String name) => switch (c) {
    Concern.gelatin => _(
      'Which animal is the $name made from, and is it halal certified?',
      '$name کس جانور سے بنا ہے، اور کیا یہ حلال سرٹیفائیڈ ہے؟',
    ),
    Concern.slaughter => _(
      'Which animal does the $name come from, was it slaughtered according to '
          'Islamic law, and who certified it?',
      '$name کس جانور کا ہے، کیا اسے شرعی طریقے سے ذبح کیا گیا، اور تصدیق کس '
          'ادارے نے کی؟',
    ),
    Concern.animal => _(
      'Is the $name made from plant, synthetic, microbial or animal material? '
          'If animal, which animal, and is it halal certified?',
      '$name پودوں، مصنوعی مواد، جراثیم یا جانور میں سے کس سے بنا ہے؟ اگر جانور '
          'سے، تو کون سا جانور، اور کیا وہ حلال سرٹیفائیڈ ہے؟',
    ),
    Concern.rennet => _(
      'Which rennet or enzyme was used for the $name: microbial, plant or '
          'animal? If animal, is it halal certified?',
      '$name کے لیے کون سا رینٹ یا انزائم استعمال ہوا: جراثیمی، نباتاتی یا '
          'حیوانی؟ اگر حیوانی، تو کیا وہ حلال سرٹیفائیڈ ہے؟',
    ),
    Concern.khamr => _(
      'Does the $name contain alcohol, or come from wine or beer? How much '
          'alcohol is left in the finished product?',
      'کیا $name میں الکحل ہے، یا یہ شراب یا بیئر سے بنا ہے؟ تیار چیز میں کتنی '
          'الکحل باقی رہتی ہے؟',
    ),
    Concern.disputed => _(
      'Has a halal certifier approved the $name in this product? Which one?',
      'کیا کسی حلال ادارے نے اس چیز میں $name کی منظوری دی ہے؟ کس ادارے نے؟',
    ),
    Concern.mixture => _(
      'What is in the $name? Does it contain alcohol, or anything from animals?',
      '$name میں کیا کیا شامل ہے؟ کیا اس میں الکحل یا کوئی حیوانی چیز ہے؟',
    ),
    Concern.fermentation => _(
      'Is the $name made by fermentation? If so, is the growth medium free of '
          'pig and other non-halal material?',
      'کیا $name خمیر کے عمل سے بنا ہے؟ اگر ہاں، تو کیا اس عمل میں استعمال '
          'ہونے والا مواد سور اور دوسری حرام چیزوں سے پاک ہے؟',
    ),
    Concern.enzyme => _(
      'Which enzymes are used to make the $name, and do they come from '
          'microbes, plants or animals?',
      '$name بنانے میں کون سے انزائم استعمال ہوئے، اور وہ جراثیم، پودوں یا '
          'جانوروں میں سے کس سے ہیں؟',
    ),
    Concern.carrier => _(
      'Which solvent, carrier or coating is used with the $name? Does it '
          'contain alcohol or gelatin?',
      '$name کے ساتھ کون سا محلول یا کوٹنگ استعمال ہوئی؟ کیا اس میں الکحل یا '
          'جیلاٹن ہے؟',
    ),
    Concern.condition => _(
      'Is anything from animals used to make or process the $name, for example '
          'bone char, enzymes or additives?',
      'کیا $name بنانے یا صاف کرنے میں کوئی حیوانی چیز استعمال ہوتی ہے، مثلاً '
          'ہڈی کا کوئلہ، انزائم یا کوئی اور جزو؟',
    ),
    Concern.listed => _(
      'What is the $name made from, and is it halal certified?',
      '$name کس چیز سے بنا ہے، اور کیا یہ حلال سرٹیفائیڈ ہے؟',
    ),
  };

  /// One message with the questions about every doubtful ingredient.
  String message(Iterable<IngredientResult> items) => [
    _(
      'Hello,\nI would like to know if your product [product name] is suitable '
          'for Muslims. Is it halal certified, and by whom? If not:',
      'السلام علیکم،\nمیں جاننا چاہتا/چاہتی ہوں کہ آپ کی پروڈکٹ [پروڈکٹ کا نام] '
          'حلال ہے یا نہیں۔ کیا یہ حلال سرٹیفائیڈ ہے، اور کس ادارے سے؟ اگر '
          'نہیں، تو:',
    ),
    for (final (i, item) in items.indexed)
      '${i + 1}. ${question(item.record!.concern!, item.input)}',
    _('Thank you.', 'شکریہ۔'),
  ].join('\n');

  String get copyQuestion => _('Copy question', 'سوال کاپی کریں');
  String get copyMessage =>
      _('Copy questions for the manufacturer', 'کمپنی کے لیے سوالات کاپی کریں');
  String get copyInEnglish => 'انگریزی میں کاپی کریں';
  String get copied => _('Copied.', 'کاپی ہو گیا۔');

  String listedAs(String name, String verifiedOn) => _(
    'Listed as $name. Sources checked $verifiedOn.',
    'ڈیٹا بیس میں نام: $name۔ حوالے جانچنے کی تاریخ: $verifiedOn۔',
  );
  String get noBrowser => _(
    'No browser could open this link.',
    'یہ لنک کھولنے کے لیے کوئی براؤزر نہیں ملا۔',
  );

  // Online lookup.
  String lookUp(int n) => _(
    n == 1
        ? 'Look up 1 unlisted name online'
        : 'Look up $n unlisted names online',
    '$n نامعلوم نام انٹرنیٹ پر تلاش کریں',
  );
  String get consentTitle =>
      _('Use the internet?', 'کیا انٹرنیٹ استعمال کریں؟');
  String consent(List<String> names) => _(
    'These names will be sent to wikidata.org, pubchem.ncbi.nlm.nih.gov and '
        'halalmui.org:\n\n${names.join('\n')}\n\nNothing else is sent. Like any '
        'website, they can see your internet address.',
    'یہ نام wikidata.org، pubchem.ncbi.nlm.nih.gov اور halalmui.org کو بھیجے '
        'جائیں گے:\n\n${names.join('\n')}\n\nاس کے علاوہ کچھ نہیں بھیجا جاتا۔ ہر '
        'ویب سائٹ کی طرح وہ آپ کا انٹرنیٹ ایڈریس دیکھ سکتی ہیں۔',
  );
  String get stayOffline => _('Stay offline', 'آف لائن رہیں');
  String get agree => _('Look up', 'تلاش کریں');
  String verified(int n, int total) =>
      _('Verified $n of $total.', '$total میں سے $n کی تصدیق ہوئی۔');

  String lookupMessage(LookupResult r) {
    final name = r.identity;
    return switch (r.outcome) {
      LookupOutcome.verified => _(
        'Identified as $name and saved for offline use.',
        'اس کی شناخت $name کے طور پر ہوئی اور اسے آف لائن استعمال کے لیے محفوظ کر '
            'لیا گیا۔',
      ),
      LookupOutcome.noRuling => _(
        'Identified as $name, but none of the halal authorities used by this '
            'app rules on it. It stays Unknown.',
        'اس کی شناخت $name کے طور پر ہوئی، لیکن ایپ کے کسی حوالے میں اس کا حکم '
            'نہیں ملا۔ یہ نامعلوم رہے گا۔',
      ),
      LookupOutcome.unconfirmed => _(
        'Wikidata lists it as "$name", but PubChem does not confirm this. It '
            'stays Unknown.',
        'Wikidata کے مطابق یہ "$name" ہے، لیکن PubChem نے تصدیق نہیں کی۔ یہ '
            'نامعلوم رہے گا۔',
      ),
      LookupOutcome.ambiguous => _(
        'This name can mean more than one substance. It stays Unknown.',
        'یہ نام ایک سے زیادہ چیزوں کا ہو سکتا ہے۔ یہ نامعلوم رہے گا۔',
      ),
      LookupOutcome.notFound => _(
        'No source identifies this name. It stays Unknown.',
        'کسی ذریعے میں یہ نام نہیں ملا۔ یہ نامعلوم رہے گا۔',
      ),
      LookupOutcome.offline => _(
        'No internet connection.',
        'انٹرنیٹ دستیاب نہیں۔',
      ),
      LookupOutcome.busy => _(
        'A source is busy. Try again later.',
        'ویب سائٹ مصروف ہے۔ کچھ دیر بعد کوشش کریں۔',
      ),
    };
  }

  String onlineLookup(String message) =>
      _('Online lookup: $message', 'آن لائن تلاش: $message');
  String get articles => _(
    'Articles by LPPOM (Indonesia) for your own reading. They do not change '
        'the status.',
    'LPPOM (انڈونیشیا) کے مضامین، صرف آپ کے مطالعے کے لیے۔ ان سے نتیجہ نہیں '
        'بدلتا۔',
  );
}
