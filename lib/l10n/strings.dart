import '../core/models.dart';
import '../lookup/lookup_service.dart';
import '../speech/speech_service.dart';

/// Every text of the interface.
///
/// Ingredient explanations come from the database.
class Strings {
  const Strings();

  // General.
  String get appName => 'Halal Ingredient Checker';
  String get tryAgain => 'Try again';
  String get databaseErrorTitle =>
      'The ingredient database could not be opened';
  String get databaseError =>
      'Free some storage space, then try again. If that does not help, '
      'reinstall the app.';

  // Home.
  String get tagline => 'Check the ingredients on a food label. Works offline.';
  String get scan => 'Scan ingredients';
  String get enterManually => 'Enter manually';
  String get notCertification =>
      'This app checks ingredient names. It does not certify products and it is '
      'not a fatwa.';

  String status(HalalStatus s) => switch (s) {
    HalalStatus.halal => 'Halal',
    HalalStatus.haram => 'Haram',
    HalalStatus.mashbooh => 'Mashbooh',
    HalalStatus.unknown => 'Unknown',
  };

  String statusMeaning(HalalStatus s) => switch (s) {
    HalalStatus.halal => 'Permitted by the sources cited',
    HalalStatus.haram => 'Forbidden',
    HalalStatus.mashbooh => 'Doubtful: depends on the source or process',
    HalalStatus.unknown => 'No reliable ruling found',
  };

  String risk(Risk r) => switch (r) {
    Risk.high => 'high risk',
    Risk.low => 'low risk',
  };

  String statusWithRisk(HalalStatus s, Risk? r) =>
      r == null ? status(s) : '${status(s)}${', '}${risk(r)}';

  String riskMeaning(Risk r) => switch (r) {
    Risk.high =>
      'High risk: it may itself be haram, or contain something haram.',
    Risk.low =>
      'Low risk: the doubt is about how it was made, or no haram source is '
          'named. It is still not cleared as halal.',
  };

  // Browse.
  String get browse => 'Browse ingredients';
  String get searchHint => 'Name or E-number, in English';
  String get browseNote => 'Not listed here does not mean halal.';
  String get all => 'All';
  String found(int n) => n == 1 ? '1 ingredient' : '$n ingredients';

  // Manual entry.
  String get enterTitle => 'Enter ingredients';
  String get enterHint =>
      'Type or paste the list in English.\nExample: sugar, gelatin, E471';
  String get enterEmpty => 'Enter at least one ingredient.';
  String get next => 'Continue';

  // Voice.
  String get speak => 'Say an ingredient';
  String get voiceTitle => 'Say an ingredient';
  String language(SpokenLanguage l) => switch (l) {
    SpokenLanguage.english => 'English',
    SpokenLanguage.urdu => 'Urdu',
  };
  String voiceHelp(SpokenLanguage l) => switch (l) {
    SpokenLanguage.english =>
      'Tap the microphone and say one or more ingredients, for example "sugar '
          'and gelatin" or "E four seven one".',
    SpokenLanguage.urdu =>
      'Tap the microphone and say one or more ingredients in Urdu, for '
          'example "چینی اور جیلاٹن".',
  };
  String get startListening => 'Start listening';
  String get stopListening => 'Stop listening';
  String get listening => 'Listening… Tap again when you have finished.';
  String get preparing => 'Please wait…';
  String get youSaid => 'Is this what you said?';
  String get voiceCheckFirst =>
      'Remove anything that is wrong and say it again.';
  String get notListed => 'Not in the database. It will show as Unknown.';
  String heardAs(String heard, String? english) =>
      english == null || english.toLowerCase() == heard.toLowerCase()
      ? heard
      : '$heard = ${english[0].toUpperCase()}${english.substring(1)}';
  String get orDidYouSay => 'Or did you say:';
  String get voiceOffline =>
      'Recognised on your phone. Your voice was not sent anywhere.';
  String get voiceService =>
      'Recognised by your phone\'s speech service, which may use the internet.';

  String serviceTitle(SpokenLanguage l) =>
      'Use your phone\'s speech service for ${language(l)}?';
  String serviceConsent(SpokenLanguage l, {required bool canDownload}) =>
      'Your phone cannot confirm that it recognises ${language(l)} offline'
      '${canDownload ? ' yet' : ''}. Its speech service may send your voice '
      'over the internet to the company that runs it, usually Google or '
      'Apple. This app keeps no recording.'
      '${canDownload ? '\n\nYou can also download the language file once and '
                'then speak offline.' : ''}';
  String get useService => 'Use it';
  String get notNow => 'Not now';
  String get download => 'Download';
  String get downloadStarted =>
      'The download was requested. Your phone may ask you to confirm it. Try '
      'again when it has finished.';

  String noSpeech(SpokenLanguage l) =>
      'This phone cannot recognise spoken ${language(l)}. '
      '${l == SpokenLanguage.urdu ? 'Speak in English' : 'Scan the label'} or '
      'enter the ingredient manually.';
  String speechProblem(SpeechProblem p, SpokenLanguage l) => switch (p) {
    SpeechProblem.denied =>
      'Microphone access is off. Allow it for this app in your phone\'s '
          'settings.',
    SpeechProblem.nothingHeard =>
      'Nothing was understood. Hold the phone closer and try again.',
    SpeechProblem.language => noSpeech(l),
    SpeechProblem.network =>
      'The speech service could not be reached. ${language(l)} needs an '
          'internet connection on this phone.',
    SpeechProblem.failed =>
      'Speech recognition did not work. Try again, or enter the ingredient '
          'manually.',
  };

  // Review.
  String get reviewTitle => 'Review ingredients';
  String get reviewHelp =>
      'Compare this list with the label. Correct anything that is wrong or '
      'missing.';
  String get editText => 'Edit the scanned text';
  String get remove => 'Remove';
  String get add => 'Add ingredient';
  String get addFirst => 'Add at least one ingredient first.';
  String get ignored => 'Not checked, because it is not part of the list:';
  String readAs(String text) => 'Read as "$text"';
  String get check => 'Check ingredients';

  // Camera.
  String get cameraProblemTitle => 'Camera not available';
  String get cameraDenied =>
      'Camera access is off. Allow it for this app in your phone\'s settings, or '
      'enter the ingredients manually.';
  String get cameraFailed =>
      'The camera could not start. You can enter the ingredients manually.';
  String get lightOn => 'Turn light on';
  String get lightOff => 'Turn light off';
  String get noLight => 'This camera has no light.';
  String get cameraHelp =>
      'Fill the screen with the ingredient list. Tap the text to focus.';
  String get reading => 'Reading the text…';
  String get takePhoto => 'Take photo';
  String get noText => 'No text found. Move closer, hold still and try again.';
  String get photoFailed => 'The photo could not be read. Try again.';

  // Choosing the area.
  String get areaTitle => 'Choose the ingredient list';
  String get areaFound =>
      'Check that the box covers the whole ingredient list and nothing else. '
      'Drag it or its corners to change it.';
  String get areaGuess =>
      'No "Ingredients" heading was found. Drag the box and its corners over '
      'the ingredient list.';
  String get areaNutrition =>
      'This looks like a nutrition table, not an ingredient list. Take a photo '
      'of the part of the pack that says "Ingredients".';
  String get readArea => 'Read this area';
  String get retake => 'Take another photo';

  // Results.
  String get resultsTitle => 'Results';
  String get scanAgain => 'Scan again';

  String summary(ProductAssessment p) => switch (p.status) {
    HalalStatus.halal => 'Every ingredient on this list is assessed as halal.',
    HalalStatus.haram => 'At least one ingredient is haram.',
    HalalStatus.mashbooh => switch (p.risk) {
      Risk.high =>
        'At least one ingredient may itself be haram. Avoid this product '
            'unless it has a halal certificate or the manufacturer confirms '
            'the source.',
      Risk.low =>
        'The doubts are only about how ingredients were made. That is still '
            'not the same as halal.',
      null =>
        'Some ingredients are doubtful and some are unknown, so the risk '
            'cannot be rated.',
    },
    HalalStatus.unknown =>
      'At least one ingredient has no reliable ruling here, so the product '
          'cannot be called halal.',
  };

  /// "3 Halal, 1 Mashbooh, high risk" would be ambiguous, so risks are joined
  /// with a colon: "Mashbooh: 1 high risk, 2 low risk".
  String counts(ProductAssessment p) => [
    for (final s in [HalalStatus.haram, HalalStatus.unknown, HalalStatus.halal])
      if (p.count(s) > 0) '${p.count(s)} ${status(s)}',
    if (p.count(HalalStatus.mashbooh) > 0)
      '${status(HalalStatus.mashbooh)}: ${[for (final r in Risk.values)
        if (p.countRisk(r) > 0) '${p.countRisk(r)} ${risk(r)}'].join(', ')}',
  ].join(' · ');

  String get disclaimer =>
      'This is an ingredient check, not a halal certificate. It cannot see hidden '
      'processing aids or cross-contamination.';

  String containsWord(String word) => 'because of "$word"';

  /// The main text of an ingredient card.
  String explain(IngredientResult item) {
    final suggestion = item.suggestion;
    if (suggestion != null) {
      return 'Not recognised. Did the label say "${suggestion.name}"? Correct the '
          'spelling and check again.';
    }
    final record = item.record;
    if (record == null) {
      return 'This ingredient is not in the offline database, so its status cannot '
          'be given.';
    }
    return item.explanation;
  }

  String get whatToCheck => 'What to check';

  String advice(Concern c) => switch (c) {
    Concern.gelatin =>
      'Look for a halal logo, or for "fish gelatin". Without one of '
          'these, avoid it.',
    Concern.slaughter =>
      'Look for a halal logo. The slaughter is never shown in the ingredient '
          'list.',
    Concern.animal =>
      'Look for a halal logo, or words such as "vegetable origin", "plant '
          'based" or "suitable for vegetarians".',
    Concern.rennet =>
      'Look for a halal logo, or for "microbial rennet" or "vegetarian '
          'rennet".',
    Concern.khamr =>
      'Look for a halal logo. The amount of alcohol, or how the wine was '
          'converted, is not shown in the list.',
    Concern.disputed =>
      'Look for a halal logo from a certifier you trust, or ask your own '
          'scholar.',
    Concern.mixture =>
      'Look for a halal logo. Also check any sub-ingredients listed in '
          'brackets.',
    Concern.fermentation =>
      'A halal logo settles this. Otherwise ask what the microbes were grown '
          'on.',
    Concern.enzyme =>
      'A halal logo settles this. Otherwise ask where the enzymes come from.',
    Concern.carrier =>
      'A halal logo settles this. Otherwise ask which solvent, carrier or '
          'coating is used.',
    Concern.condition =>
      'A halal logo settles this. Otherwise ask whether anything from animals '
          'is used to make it.',
    Concern.listed =>
      'A halal logo settles this. Otherwise ask what it is made from.',
  };

  /// The question to send to a manufacturer about [name].
  String question(Concern c, String name) => switch (c) {
    Concern.gelatin =>
      'Which animal is the $name made from, and is it halal certified?',
    Concern.slaughter =>
      'Which animal does the $name come from, was it slaughtered according to '
          'Islamic law, and who certified it?',
    Concern.animal =>
      'Is the $name made from plant, synthetic, microbial or animal material? '
          'If animal, which animal, and is it halal certified?',
    Concern.rennet =>
      'Which rennet or enzyme was used for the $name: microbial, plant or '
          'animal? If animal, is it halal certified?',
    Concern.khamr =>
      'Does the $name contain alcohol, or come from wine or beer? How much '
          'alcohol is left in the finished product?',
    Concern.disputed =>
      'Has a halal certifier approved the $name in this product? Which one?',
    Concern.mixture =>
      'What is in the $name? Does it contain alcohol, or anything from animals?',
    Concern.fermentation =>
      'Is the $name made by fermentation? If so, is the growth medium free of '
          'pig and other non-halal material?',
    Concern.enzyme =>
      'Which enzymes are used to make the $name, and do they come from '
          'microbes, plants or animals?',
    Concern.carrier =>
      'Which solvent, carrier or coating is used with the $name? Does it '
          'contain alcohol or gelatin?',
    Concern.condition =>
      'Is anything from animals used to make or process the $name, for example '
          'bone char, enzymes or additives?',
    Concern.listed => 'What is the $name made from, and is it halal certified?',
  };

  /// One message with the questions about every doubtful ingredient.
  String message(Iterable<IngredientResult> items) => [
    'Hello,\nI would like to know if your product [product name] is suitable '
        'for Muslims. Is it halal certified, and by whom? If not:',
    for (final (i, item) in items.indexed)
      '${i + 1}. ${question(item.record!.concern!, item.input)}',
    'Thank you.',
  ].join('\n');

  String get copyQuestion => 'Copy question';
  String get copyMessage => 'Copy questions for the manufacturer';
  String get copied => 'Copied.';

  String listedAs(String name, String verifiedOn) =>
      'Listed as $name. Sources checked $verifiedOn.';
  String get noBrowser => 'No browser could open this link.';

  // Online lookup.
  String lookUp(int n) => n == 1
      ? 'Look up 1 unlisted name online'
      : 'Look up $n unlisted names online';
  String get consentTitle => 'Use the internet?';
  String consent(List<String> names) =>
      'These names will be sent to wikidata.org, pubchem.ncbi.nlm.nih.gov and '
      'halalmui.org:\n\n${names.join('\n')}\n\nNothing else is sent. Like any '
      'website, they can see your internet address.';
  String get stayOffline => 'Stay offline';
  String get agree => 'Look up';
  String verified(int n, int total) => 'Verified $n of $total.';

  String lookupMessage(LookupResult r) {
    final name = r.identity;
    return switch (r.outcome) {
      LookupOutcome.verified =>
        'Identified as $name and saved for offline use.',
      LookupOutcome.noRuling =>
        'Identified as $name, but none of the halal authorities used by this '
            'app rules on it. It stays Unknown.',
      LookupOutcome.unconfirmed =>
        'Wikidata lists it as "$name", but PubChem does not confirm this. It '
            'stays Unknown.',
      LookupOutcome.ambiguous =>
        'This name can mean more than one substance. It stays Unknown.',
      LookupOutcome.notFound =>
        'No source identifies this name. It stays Unknown.',
      LookupOutcome.offline => 'No internet connection.',
      LookupOutcome.busy => 'A source is busy. Try again later.',
    };
  }

  String onlineLookup(String message) => 'Online lookup: $message';
  String get articles =>
      'Articles by LPPOM (Indonesia) for your own reading. They do not change '
      'the status.';
}
