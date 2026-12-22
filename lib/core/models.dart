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
    this._status,
  });

  final String input;
  final MatchKind kind;
  final IngredientRecord? record;

  /// A halal ingredient with a similar spelling, offered for confirmation.
  final IngredientRecord? suggestion;
  final HalalStatus? _status;

  HalalStatus get status => _status ?? record?.status ?? HalalStatus.unknown;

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
}
