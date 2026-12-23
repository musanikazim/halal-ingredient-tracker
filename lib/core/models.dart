/// Halal status of a single ingredient.
enum HalalStatus {
  halal('Halal'),
  haram('Haram'),
  mashbooh('Mashbooh'),
  unknown('Unknown');

  const HalalStatus(this.label);
  final String label;

  static HalalStatus parse(String value) =>
      values.firstWhere((s) => s.name == value, orElse: () => unknown);
}

/// How serious the doubt about a Mashbooh ingredient is.
enum Risk { high, low }

/// Why an ingredient is Mashbooh. Each reason belongs to one risk level and has
/// its own advice in lib/l10n. See data/concerns.psv for who has which.
enum Concern {
  /// Usually or often made from pigs.
  gelatin(Risk.high),

  /// Meat or fat, halal only after halal slaughter.
  slaughter(Risk.high),

  /// May come from pig or other animal fat, bone or tissue.
  animal(Risk.high),

  /// Dairy made with rennet, which may come from an animal.
  rennet(Risk.high),

  /// Contains, or is made from, alcohol or wine.
  khamr(Risk.high),

  /// One authority permits it and another does not.
  disputed(Risk.high),

  /// A mixture whose parts are not named.
  mixture(Risk.high),

  /// Made by microbes whose growth medium is not shown.
  fermentation(Risk.low),

  /// Made with enzymes whose source is not shown.
  enzyme(Risk.low),

  /// Solvents, carriers or coatings are not shown.
  carrier(Risk.low),

  /// Cleared by an authority under a condition a label cannot show.
  condition(Risk.low),

  /// Listed as doubtful, without a haram source being named.
  listed(Risk.low);

  const Concern(this.risk);
  final Risk risk;

  static Concern? parse(String? value) =>
      values.where((c) => c.name == value).firstOrNull;
}

/// One authority's position on an ingredient, with where to find it.
class Evidence {
  const Evidence({
    required this.title,
    required this.organisation,
    required this.url,
    required this.position,
    this.locator,
    this.published,
  });

  final String title;
  final String organisation;
  final String url;

  /// Plain-language position, for example "Lists it as doubtful".
  final String position;

  /// Clause or entry number inside the source.
  final String? locator;
  final String? published;
}

/// How a record behaves when the label also lists what it is made of.
enum CompoundKind {
  /// An ordinary ingredient.
  none,

  /// A finished food such as chocolate. Its sub-ingredients replace it when
  /// the label gives at least two of them.
  compound,

  /// A job title such as "emulsifier". Any named sub-ingredient replaces it.
  classLabel,
}

class IngredientRecord {
  const IngredientRecord({
    required this.id,
    required this.name,
    required this.status,
    required this.explanation,
    this.eNumber,
    this.category = '',
    this.verifiedOn = '',
    this.compound = CompoundKind.none,
    this.refinesId,
    this.learned = false,
    this.concern,
    this.evidence = const [],
  });

  final int id;
  final String name;
  final String? eNumber;
  final HalalStatus status;
  final String explanation;
  final String category;

  /// ISO date on which the sources were last checked.
  final String verifiedOn;
  final CompoundKind compound;

  /// The general record that this one narrows, for example soy lecithin
  /// narrows lecithin (E322).
  final int? refinesId;

  /// True when the record was saved by an online lookup on this device.
  final bool learned;

  /// Set for every Mashbooh ingredient.
  final Concern? concern;
  final List<Evidence> evidence;
}

enum MatchKind {
  /// Name, alias or E-number found in the database.
  exact,

  /// An unlisted name that contains a listed animal or alcohol term.
  keyword,

  /// Close to a listed name. Never used to call something halal.
  similar,

  /// Nothing found.
  none,
}

/// The assessment of one line of the ingredient list.
class IngredientResult {
  const IngredientResult({
    required this.input,
    required this.kind,
    this.record,
    this.suggestion,
    this.trigger,
    this._status,
  });

  final String input;
  final MatchKind kind;
  final IngredientRecord? record;

  /// A halal ingredient with a similar spelling, offered for confirmation.
  final IngredientRecord? suggestion;
  final HalalStatus? _status;

  /// The word that decided the result, when the whole name is not listed.
  final String? trigger;

  HalalStatus get status => _status ?? record?.status ?? HalalStatus.unknown;

  /// Set only for Mashbooh. High when the reason is not known.
  Risk? get risk => status == HalalStatus.mashbooh
      ? record?.concern?.risk ?? Risk.high
      : null;

  String get explanation {
    if (suggestion != null) {
      return 'Not recognised. Did the label say "${suggestion!.name}"? '
          'Correct the spelling and check again.';
    }
    final r = record;
    if (r == null) {
      return 'This ingredient is not in the offline database, so its status '
          'cannot be given.';
    }
    return switch (kind) {
      MatchKind.keyword => 'Assessed as ${r.name}. ${r.explanation}',
      MatchKind.similar => 'Read as ${r.name}. ${r.explanation}',
      _ => r.explanation,
    };
  }
}

/// Overall result for a product's ingredient list.
class ProductAssessment {
  const ProductAssessment(this.items);

  final List<IngredientResult> items;

  int count(HalalStatus status) =>
      items.where((i) => i.status == status).length;

  /// Halal only when every ingredient is halal. An empty list is unknown.
  HalalStatus get status {
    if (items.isEmpty) return HalalStatus.unknown;
    for (final s in [
      HalalStatus.haram,
      HalalStatus.mashbooh,
      HalalStatus.unknown,
    ]) {
      if (count(s) > 0) return s;
    }
    return HalalStatus.halal;
  }

  int countRisk(Risk risk) => items.where((i) => i.risk == risk).length;

  /// Risk of a Mashbooh product. Null when it cannot be rated: an unknown
  /// ingredient could be anything, so the product is not called low risk.
  Risk? get risk {
    if (status != HalalStatus.mashbooh) return null;
    if (countRisk(Risk.high) > 0) return Risk.high;
    return count(HalalStatus.unknown) > 0 ? null : Risk.low;
  }
}
