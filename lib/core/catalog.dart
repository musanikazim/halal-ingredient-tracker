import 'dart:math' as math;

import 'models.dart';
import 'normalizer.dart';

/// In-memory index over the ingredient database. Holds every rule that turns
/// one ingredient name into a result.
class IngredientCatalog {
  IngredientCatalog(
    Iterable<IngredientRecord> records,
    Map<String, int> aliases,
  ) {
    for (final r in records) {
      _byId[r.id] = r;
    }
    aliases.forEach(_index);
  }

  final Map<int, IngredientRecord> _byId = {};
  final Map<String, int> _aliases = {};

  /// Sorted word key to id. Null marks a key shared by several ingredients.
  final Map<String, int?> _sorted = {};

  int get length => _byId.length;
  Iterable<IngredientRecord> get records => _byId.values;

  void _index(String alias, int id) {
    _aliases[alias] = id;
    final key = Normalizer.sortedKey(alias);
    _sorted[key] = _sorted.containsKey(key) && _sorted[key] != id ? null : id;
  }

  /// Adds a record found online. A built-in name always wins.
  void addLearned(IngredientRecord record, String alias) {
    if (_aliases.containsKey(alias)) return;
    _byId[record.id] = record;
    _index(alias, record.id);
  }

  IngredientRecord? byENumber(String eNumber) {
    final id = _aliases[Normalizer.normalize(eNumber)];
    return id == null ? null : _byId[id];
  }

  /// Words that do not change what an ingredient is.
  static const _qualifiers = {
    'organic', 'dried', 'dehydrated', 'fresh', 'frozen', 'ground', 'powdered',
    'powder', 'granulated', 'granules', 'chopped', 'sliced', 'diced', 'raw',
    'roasted', 'toasted', 'whole', 'filtered', 'pasteurized', 'pure', 'fine',
    'coarse', 'crushed', 'grated', 'shredded', 'minced', 'freeze', 'spray',
    'certified', 'premium', 'quality', 'natural', 'non', 'gmo', 'added',
    'unsweetened', 'pieces', 'flakes', 'concentrated', 'concentrate',
    'refined', 'unrefined', 'pressed', 'cold', 'expeller', 'extra', 'virgin',
    'food', 'grade', 'edible', 'fairtrade', 'cooked', 'peeled', 'ripe', //
  };

  /// Finds a listed ingredient for [name], or null. Exact rules only.
  IngredientRecord? lookup(String name) {
    final n = Normalizer.normalize(name);
    if (n.isEmpty) return null;
    final direct = _find(n);
    if (direct != null) return direct;

    final words = n.split(' ');
    final eTokens = words.where(Normalizer.isENumber).toList();
    final rest = words.where((w) => !Normalizer.isENumber(w)).join(' ');
    if (eTokens.isNotEmpty) {
      final byText = _strip(rest);
      final byNumber = eTokens
          .map(_findENumber)
          .whereType<IngredientRecord>()
          .fold<IngredientRecord?>(null, _worse);
      if (byNumber == null) return null;
      // A number must not speak for several other words that are not listed.
      if (byText == null && (rest.split(' ').length > 3 || hasWarning(rest))) {
        return null;
      }
      if (byText == null || byText.compound != CompoundKind.none) {
        return byNumber;
      }
      // "Soy lecithin E322" is the narrower soy lecithin record.
      if (byText.refinesId == byNumber.id) return byText;
      return _worse(byText, byNumber);
    }
    return _strip(n);
  }

  IngredientRecord? _findENumber(String token) {
    final id = _aliases[token] ?? _aliases[Normalizer.eNumberBase(token)];
    return id == null ? null : _byId[id];
  }

  IngredientRecord? _find(String n) {
    if (n.isEmpty) return null;
    if (Normalizer.isENumber(n)) return _findENumber(n);
    final id = _aliases[n] ?? _aliases[_singular(n)] ?? _sortedId(n);
    return id == null ? null : _byId[id];
  }

  int? _sortedId(String n) =>
      n.contains(' ') ? _sorted[Normalizer.sortedKey(n)] : null;

  static String _singular(String n) {
    if (n.endsWith('ies') && n.length > 5) {
      return '${n.substring(0, n.length - 3)}y';
    }
    if (n.endsWith('oes')) return n.substring(0, n.length - 2);
    if (n.endsWith('s') && !n.endsWith('ss') && n.length > 3) {
      return n.substring(0, n.length - 1);
    }
    return n;
  }

  /// Tries again without a leading additive class ("emulsifier soy lecithin")
  /// and without neutral descriptions ("organic", "dried").
  IngredientRecord? _strip(String n) {
    final direct = _find(n);
    if (direct != null) return direct;
    final words = n.split(' ');
    for (var i = math.min(3, words.length - 1); i > 0; i--) {
      final head = _find(words.take(i).join(' '));
      if (head?.compound == CompoundKind.classLabel) {
        final tail = _strip(words.skip(i).join(' '));
        if (tail != null) return tail;
      }
    }
    final kept = words.where((w) => !_qualifiers.contains(w)).join(' ');
    return kept == n ? null : _find(kept);
  }

  static const _severity = {
    HalalStatus.halal: 0,
    HalalStatus.unknown: 1,
    HalalStatus.mashbooh: 2,
    HalalStatus.haram: 3,
  };

  static IngredientRecord? _worse(IngredientRecord? a, IngredientRecord b) =>
      a == null || _severity[b.status]! > _severity[a.status]! ? b : a;

  /// Words that make an unlisted name doubtful or haram. The first match wins,
  /// so "bacon flavor" is assessed as a flavouring.
  static const _alerts = <String, String>{
    'flavor': 'flavoring', 'flavors': 'flavoring', 'flavoring': 'flavoring',
    'flavorings': 'flavoring', 'aroma': 'flavoring', //
    'pork': 'pork', 'porcine': 'pork', 'swine': 'pork', 'pig': 'pork',
    'lard': 'lard', 'bacon': 'bacon', 'ham': 'ham', 'prosciutto': 'ham',
    'blood': 'blood', 'wine': 'wine', 'beer': 'beer', 'rum': 'rum',
    'brandy': 'brandy', 'whiskey': 'whiskey', 'vodka': 'vodka',
    'liqueur': 'liqueur', 'liquor': 'liquor', 'bourbon': 'bourbon',
    'tequila': 'tequila', 'mirin': 'mirin', 'sake': 'sake', //
    'gelatin': 'gelatin', 'collagen': 'collagen', 'rennet': 'rennet',
    'pepsin': 'pepsin', 'lipase': 'lipase', 'enzyme': 'enzymes',
    'enzymes': 'enzymes', 'carmine': 'carmine', 'cochineal': 'carmine',
    'shellac': 'shellac', 'whey': 'whey', 'cheese': 'cheese',
    'tallow': 'animal fat', 'beef': 'beef', 'chicken': 'chicken',
    'turkey': 'turkey', 'lamb': 'lamb', 'mutton': 'mutton', 'duck': 'duck',
    'meat': 'meat', 'sausage': 'sausage', 'poultry': 'poultry',
    'animal': 'animal fat', 'monoglycerides': 'monoglycerides',
    'diglycerides': 'diglycerides', 'glycerides': 'glycerides',
    'emulsifier': 'emulsifier', 'emulsifiers': 'emulsifier',
    'alcohol': 'alcohol', 'ethanol': 'alcohol', 'chocolate': 'chocolate', //
  };

  /// Words that reverse or change the meaning of an alert word.
  static const _alertBlockers = {
    'free', 'no', 'not', 'without', 'non', 'imitation', 'vegan', 'vegetarian',
    'veggie', 'alternative', 'substitute', 'plant', 'root', 'ginger',
    'cetyl', 'stearyl', 'benzyl', 'cetearyl', 'polyvinyl', 'orange',
    'nut', 'coconut', 'butternut', //
  };

  /// True when [text] has a word that alone makes an ingredient haram or
  /// likely to be of animal origin.
  bool hasWarning(String text) => Normalizer.normalize(
    text,
  ).split(' ').any((w) => _strongAlerts.contains(w));

  static const _strongAlerts = {
    'pork', 'porcine', 'swine', 'pig', 'lard', 'bacon', 'ham', 'blood',
    'wine', 'beer', 'rum', 'brandy', 'whiskey', 'vodka', 'liqueur', 'alcohol',
    'gelatin', 'collagen', 'rennet', 'carmine', 'animal', 'tallow', //
  };

  /// Assesses one line of an ingredient list.
  IngredientResult classify(String input) {
    final record = lookup(input);
    if (record != null) {
      return IngredientResult(
        input: input,
        kind: MatchKind.exact,
        record: record,
      );
    }
    final n = Normalizer.normalize(input);
    final words = n.split(' ');
    if (!words.any(_alertBlockers.contains)) {
      for (final entry in _alerts.entries) {
        if (!words.contains(entry.key)) continue;
        final alert = _find(entry.value);
        if (alert != null && alert.status != HalalStatus.halal) {
          return IngredientResult(
            input: input,
            kind: MatchKind.keyword,
            record: alert,
            trigger: input
                .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
                .firstWhere(
                  (w) => Normalizer.normalize(w) == entry.key,
                  orElse: () => entry.key,
                ),
          );
        }
      }
    }
    final similar = _similar(n);
    if (similar == null) {
      return IngredientResult(input: input, kind: MatchKind.none);
    }
    // A guess about spelling must never clear an ingredient.
    final safe =
        similar.status == HalalStatus.haram ||
        similar.status == HalalStatus.mashbooh;
    return safe
        ? IngredientResult(
            input: input,
            kind: MatchKind.similar,
            record: similar,
          )
        : IngredientResult(
            input: input,
            kind: MatchKind.similar,
            suggestion: similar,
            status: HalalStatus.unknown,
          );
  }

  /// Best close spelling, or null when none is close or several disagree.
  IngredientRecord? _similar(String n) {
    if (n.length < 5 || n.split(' ').any(Normalizer.isENumber)) return null;
    final limit = n.length >= 9 ? 2 : 1;
    var best = limit + 1;
    final ids = <int>{};
    _aliases.forEach((alias, id) {
      if ((alias.length - n.length).abs() > limit || alias.length < 5) return;
      final d = distance(n, alias, limit);
      if (d < best) {
        best = d;
        ids
          ..clear()
          ..add(id);
      } else if (d == best && d <= limit) {
        ids.add(id);
      }
    });
    return ids.length == 1 ? _byId[ids.first] : null;
  }

  /// Letters that a camera confuses.
  static String _confuse(String s) => s
      .replaceAll('rn', 'm')
      .replaceAll(RegExp('[l1|!]'), 'i')
      .replaceAll('0', 'o')
      .replaceAll('5', 's')
      .replaceAll('8', 'b')
      .replaceAll('6', 'g');

  /// The listed name that [read] is a small misreading of, or null.
  ///
  /// A name never moves to Halal when a doubtful, haram or unknown name is
  /// nearly as close.
  String? correct(String read) {
    final n = Normalizer.normalize(read);
    if (n.length < 4 || n.split(' ').any(Normalizer.isENumber)) return null;
    final seen = _confuse(n);
    final limit = n.length >= 9
        ? 2
        : n.length >= 6
        ? 1
        : 0;
    final distances = <String, int>{};
    for (final alias in _aliases.keys) {
      if ((alias.length - n.length).abs() > limit + 2 || alias.length < 4) {
        continue;
      }
      if (Normalizer.isENumber(alias)) continue;
      final d = distance(seen, _confuse(alias), limit + 1);
      if (d <= limit + 1) distances[alias] = d;
    }
    if (distances.isEmpty) return null;
    final best = distances.values.reduce(math.min);
    if (best > limit) return null;
    final winners = [
      for (final e in distances.entries)
        if (e.value == best) e.key,
    ];
    if (winners.map((a) => _aliases[a]).toSet().length > 1) return null;
    final record = _byId[_aliases[winners.first]]!;
    if (record.status == HalalStatus.halal &&
        distances.entries.any(
          (e) =>
              e.value <= best + 1 &&
              _byId[_aliases[e.key]]!.status != HalalStatus.halal,
        )) {
      return null;
    }
    return winners.first;
  }

  /// Edit distance with adjacent swaps. Stops early past [limit].
  static int distance(String a, String b, int limit) {
    var prev2 = List<int>.filled(b.length + 1, 0);
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final row = List<int>.filled(b.length + 1, i);
      var low = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var v = math.min(
          math.min(prev[j] + 1, row[j - 1] + 1),
          prev[j - 1] + cost,
        );
        if (i > 1 &&
            j > 1 &&
            a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
          v = math.min(v, prev2[j - 2] + 1);
        }
        row[j] = v;
        low = math.min(low, v);
      }
      if (low > limit) return limit + 1;
      prev2 = prev;
      prev = row;
    }
    return prev[b.length];
  }

  /// Built-in ingredients for browsing, in alphabetical order. [query] may be
  /// part of a name, another name or an E-number.
  List<IngredientRecord> browse({
    String query = '',
    HalalStatus? status,
    Risk? risk,
  }) {
    final q = Normalizer.normalize(query);
    final hits = q.isEmpty
        ? null
        : {
            for (final MapEntry(:key, :value) in _aliases.entries)
              if (key.startsWith(q) || key.contains(' $q')) value,
          };
    return [
      for (final r in _byId.values)
        if (!r.learned &&
            (hits == null || hits.contains(r.id)) &&
            (status == null || r.status == status) &&
            (risk == null || r.concern?.risk == risk))
          r,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  static final _letter = RegExp(r'\p{L}', unicode: true);

  /// Assesses a whole list. Repeated lines are shown once.
  ProductAssessment assess(Iterable<String> inputs) {
    final seen = <String>{};
    final items = <IngredientResult>[];
    for (final raw in inputs) {
      final input = raw.trim();
      var key = Normalizer.normalize(input);
      // A name in another script must show as Unknown, not disappear.
      if (key.isEmpty && input.contains(_letter)) key = input;
      if (key.isNotEmpty && seen.add(key)) items.add(classify(input));
    }
    return ProductAssessment(items);
  }
}
