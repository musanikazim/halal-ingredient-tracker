import 'dart:math' as math;

import 'catalog.dart';
import 'models.dart';
import 'normalizer.dart';

class ParsedLabel {
  const ParsedLabel(
    this.ingredients, {
    this.ignored = '',
    this.corrected = const {},
  });

  /// Individual ingredient names in label order.
  final List<String> ingredients;

  /// Text after the ingredient list, such as "May contain traces of nuts".
  final String ignored;

  /// Names whose spelling was corrected, with the text as it was read.
  final Map<String, String> corrected;
}

/// Splits label text into individual ingredients. Knows about nested
/// brackets, additive classes ("Emulsifier: E471"), percentages and the text
/// that usually surrounds an ingredient list.
class IngredientParser {
  const IngredientParser(this.catalog, {this.scanned = false});

  final IngredientCatalog catalog;

  /// The text comes from a photo: small misreadings are corrected, and scraps
  /// that cannot be words are left out.
  final bool scanned;

  /// "Ingredients:" anywhere, or the bare word at the start of a line. The
  /// word in running text ("see ingredients in bold") is not a heading.
  /// A short scrap before it is an icon or a bullet. "Ingredients of" and
  /// "Ingredients for" start a title, which is skipped to the end of its line.
  static final _header = RegExp(
    r'\bingredients?(?:\s+list)?\s*[:;]\s*|'
    r'^\W*(?:\S{1,3}\s+)?ingredients?\s+(?:of|for)\b[^\n:]*:?\s*|'
    r'^\W*(?:\S{1,2}\s+)?ingredients?(?:\s+list)?\b\s*[.\-]?\s*',
    caseSensitive: false,
    multiLine: true,
  );

  static final _headingWord = RegExp(
    r'(?<![a-zà-ü0-9])(?:[il1|!jn][a-zà-ü0-9|!]{6,11}|ingred [a-z]{3,5})'
    r'(?![a-zà-ü0-9])',
    caseSensitive: false,
  );

  /// Repairs "lngredients", "INGREDlENTS" and other near misses.
  static String _repairHeading(String text) =>
      text.replaceAllMapped(_headingWord, (m) {
        final word = m[0]!.toLowerCase().replaceAll(RegExp('[éè]'), 'e');
        return IngredientCatalog.distance(word, 'ingredients', 2) <= 2
            ? 'Ingredients'
            : m[0]!;
      });

  static RegExpMatch? _headingOf(String line) {
    final fixed = _repairHeading(line);
    final match = _header.firstMatch(fixed);
    // Far into a line it is running text.
    return match == null || match.start > 40 ? null : match;
  }

  static bool isHeading(String line) => _headingOf(line) != null;

  /// True for "Ingredients of ..." and "Ingredients for ...".
  static bool isTitle(String line) => RegExp(
    r'ingredients?\s+(?:of|for)\b',
    caseSensitive: false,
  ).hasMatch(_repairHeading(line));

  static bool hasTextAfterHeading(String line) {
    final match = _headingOf(line);
    return match != null &&
        _repairHeading(line).substring(match.end).trim().length > 2;
  }

  /// True when [line] begins something that is not the ingredient list.
  static bool startsAfterList(String line) {
    final match = _end.firstMatch(line);
    return match != null && match.start < 3;
  }

  static const _allergens =
      r'(?:milk|wheat|soy|soya|eggs?|gluten|nuts?|peanuts?|tree nuts?|sesame|'
      r'fish|shellfish|barley|oats|celery|mustard|sulphites|sulfites)';

  /// The start of text that is not part of the ingredient list.
  static final _end = RegExp(
    r'(?:\bmay (?:also )?contains?\b|\ballerg(?:y|en|ens|ies)\b|'
    r'\bcontains\s*:|(?<=[.\n]\s{0,3})contains\s+'
    '$_allergens'
    r'\b|\bnutrition(?:al)?\s+(?:facts|information|value)|'
    r'\b(?:estimated |total )?calories\b|\bcustomer (?:services?|care)\b|'
    r'(?<=^|\n)\W*(?:\S{1,2}\s+)?(?:steps|method|instructions|preparation|'
    r'how to (?:make|prepare|cook)|serving suggestions?)\b|'
    r'\bbest before\b|\buse by\b|\bexpiry\b|\bstore in\b|\bstorage\b|'
    r'\bkeep (?:refrigerated|in a cool)|\bnet (?:wt|weight)\b|'
    r'\b(?:manufactured|distributed|produced|packed|imported|made) '
    r'(?:by|in|for|on)\b|\bproduct of\b|\bdirections\b|'
    r'\bfor allergens\b|\bsee ingredients in bold\b|'
    r'\bcereals containing gluten\b|\bkeep out of reach\b|\bserving size\b|'
    r'\bsuitable for\b|\bgenetically (?:modified|engineered)\b|'
    r'\b(?:any )?questions or comments\b|\btoll[ -]free\b|\bwww\b|'
    r'\bhttps?\b|\bvisit (?:us|our)\b|\bcooking instructions\b|'
    r'\buse (?:for|only|as)\b|\bshake well\b|\bkeep frozen\b|'
    r'\bserve chilled\b|\bnet volume\b|\bnotice\b|\bwarnings?\b|\bp\.? ?o\.? box\b)',
    caseSensitive: false,
  );

  static final _percent = RegExp(
    r'\(?\s*(?:\bmin(?:imum)?\.?|\bmax(?:imum)?\.?|<|>|~)?\s*\d+(?:[.,]\d+)?\s*%\s*'
    r'(?:min(?:imum)?\b\.?|max(?:imum)?\b\.?)?\s*\)?',
    caseSensitive: false,
  );

  static final _lessThan = RegExp(
    r'\b(?:and\s+)?(?:contains?\s+)?(?:less than\s*)?\d*\s*%?\s*'
    r'(?:or less|less than)\s*(?:\d+\s*%)?\s*(?:of)?\s*'
    r'(?:each of\s*)?(?:the following)?\s*[:\-]?\s*',
    caseSensitive: false,
  );

  ParsedLabel parse(String text) {
    final s = _repairHeading(
      text.replaceAll('\r', '\n').replaceAll('\u00ad', ''),
    );
    final headers = _header.allMatches(s).toList();
    if (headers.length < 2) {
      return _parseList(headers.isEmpty ? s : s.substring(headers.single.end));
    }

    // Several lists: one language each, or one for each part of the product.
    // Keep those that are mostly names from the database.
    final lists = [
      for (final (i, h) in headers.indexed)
        _parseList(
          s.substring(
            h.end,
            i + 1 < headers.length ? headers[i + 1].start : s.length,
          ),
        ),
    ];
    int known(ParsedLabel l) =>
        l.ingredients.where((n) => catalog.lookup(n) != null).length;
    final best = lists.reduce((a, b) => known(b) > known(a) ? b : a);
    final kept = [
      for (final l in lists)
        if (identical(l, best) ||
            known(l) > 1 && known(l) * 2 >= l.ingredients.length)
          l,
    ];
    return ParsedLabel(
      _dedupe([for (final l in kept) ...l.ingredients]),
      corrected: {for (final l in kept) ...l.corrected},
      ignored: kept.map((l) => l.ignored).where((i) => i.isNotEmpty).join(' '),
    );
  }

  ParsedLabel _parseList(String list) {
    var s = list;
    final skipped = <String>[];
    final end = _endOfList(s);
    if (end >= 0) {
      skipped.add(s.substring(end));
      s = s.substring(0, end);
    }

    s = _joinLines(s).replaceAllMapped(_composition, (m) {
      // Never drop a statement that names something doubtful by itself.
      if (catalog.hasWarning(m[0]!)) return m[0]!;
      skipped.insert(0, m[0]!);
      return '. ';
    });
    s = s
        .replaceAll(_notLatin, ' ')
        .replaceAll(_lessThan, ', ')
        .replaceAll(_percent, ' ')
        .replaceAll(RegExp(r'[*†‡^°®™"“”_]'), ' ')
        .replaceAll(RegExp(r'\band\s*/\s*or\b', caseSensitive: false), ' or ')
        .replaceAll(RegExp(r'[\[{]'), '(')
        .replaceAll(RegExp(r'[\]}]'), ')');

    s = _dropLooseBrackets(s);
    final out = <String>[];
    for (final node in _split(s)) {
      _emit(node, out, inAdditiveClass: false);
    }
    final corrected = <String, String>{};
    if (scanned) {
      final names = [for (final n in out) ..._correct(n, corrected, skipped)];
      out
        ..clear()
        ..addAll(names);
    }
    return ParsedLabel(
      _dedupe(out),
      corrected: corrected,
      ignored: skipped.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
    );
  }

  static final _capitals = RegExp(r'^[^a-z]{1,4}$');

  /// Hindi or Arabic in brackets is read as a few meaningless capitals.
  bool _scrap(String name) {
    final text = _clean(name);
    return scanned &&
        RegExp(r'^(?:\S{1,3}(?:\s|$))+$').hasMatch(text) &&
        !RegExp(r'\d{3}').hasMatch(text) &&
        catalog.lookup(text) == null &&
        !catalog.hasWarning(text);
  }

  /// Corrects one scanned name. May return several when commas were lost, and
  /// none when nothing readable is left.
  List<String> _correct(
    String name,
    Map<String, String> corrected,
    List<String> skipped,
  ) {
    if (catalog.lookup(name) != null) return [name];

    // An icon or bullet read as a letter: "O Salt", "l Turmeric".
    final bare = name.replaceFirst(RegExp(r'^\S\s+(?=\S{3})'), '');
    if (bare != name && catalog.lookup(bare) != null) return [bare];

    final words = bare.split(' ');

    // "Cumin powder RI Y3S": a listed name, then Hindi read as capitals.
    for (var n = words.length - 1; n > 0; n--) {
      if (!_capitals.hasMatch(words[n]) || catalog.lookup(words[n]) != null) {
        break;
      }
      final name = words.take(n).join(' ');
      if (name == name.toUpperCase() || catalog.lookup(name) == null) continue;
      final rest = words.skip(n).join(' ');
      if (catalog.hasWarning(rest)) break;
      skipped.add(rest);
      return [name];
    }
    if (words.every((w) => w.length < 3)) {
      skipped.add(bare);
      return const [];
    }

    final fixed = catalog.correct(bare);
    if (fixed != null) {
      corrected[fixed] = name;
      return [fixed];
    }

    // "Onion powder chilli powder": the comma between them was not read.
    if (words.length > 2) {
      final parts = _knownParts(words);
      if (parts != null) {
        for (final (part, fixed) in parts) {
          if (part != fixed) corrected[fixed] = part;
        }
        return [for (final (_, fixed) in parts) fixed];
      }
    }
    return [bare];
  }

  /// Divides [words] into as few listed names as possible, or returns null
  /// when anything is left over. Each entry holds the text read and the name.
  List<(String, String)>? _knownParts(List<String> words) {
    final best = List<List<(String, String)>?>.filled(words.length + 1, null);
    best[0] = const [];
    for (var end = 1; end <= words.length; end++) {
      for (var start = math.max(0, end - 5); start < end; start++) {
        final before = best[start];
        if (before == null) continue;
        if (best[end] != null && best[end]!.length < before.length + 1) {
          continue;
        }
        final part = words.sublist(start, end).join(' ');
        final name = catalog.lookup(part) != null
            ? part
            : catalog.correct(part);
        if (name != null) best[end] = [...before, (part, name)];
      }
    }
    final parts = best[words.length];
    // "Natural onion flavour" is one flavouring.
    final flavour = parts?.any(
      (p) => Normalizer.normalize(p.$2).startsWith('flavor'),
    );
    return flavour ?? true ? null : parts;
  }

  /// "Milk chocolate contains milk solids 14% minimum." describes an
  /// ingredient and adds none.
  static final _composition = RegExp(
    r'(?<=[.;\n]\s*)[^.,;:()\n]*\bcontains?\b[^.;()]*'
    r'(?:\bmin(?:imum)?\b|\bin addition to\b)[^.;()]*(?:[.;]|$)',
    caseSensitive: false,
  );

  /// Hindi, Urdu, Arabic, Chinese and other scripts the database has no names
  /// in.
  static final _notLatin = RegExp(
    r'[\u0590-\u1cff\u3040-\ud7ff\ufb1d-\ufeff]+',
  );

  /// Where the ingredient list stops, or -1. A phrase inside brackets, as in
  /// "cheese (contains: milk), lard", does not stop it.
  static int _endOfList(String s) {
    for (final m in _end.allMatches(s)) {
      final open = s.lastIndexOf(RegExp(r'[(\[{]'), m.start);
      final closed = s.lastIndexOf(RegExp(r'[)\]}]'), m.start);
      final next = s.indexOf(RegExp(r'[()\[\]{}]'), m.end);
      final inside = open > closed && next >= 0 && ')]}'.contains(s[next]);
      if (!inside) return m.start;
    }
    return -1;
  }

  /// A pack prints a list as running text, separated by commas, that wraps
  /// anywhere. A recipe prints one ingredient on each line. Few separators for
  /// the number of lines mean the second kind, and there a line break counts.
  static String _joinLines(String s) {
    final lines = s
        .replaceAll(RegExp(r'(?<=[a-z])-[ \t]*\n\s*(?=[a-z])'), '-')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return '';
    final separators = RegExp(r'[,;•·|]').allMatches(lines.join(' ')).length;
    final running = separators >= 0.5 * (lines.length - 1) && separators > 0;

    final out = StringBuffer(lines.first);
    for (var i = 1; i < lines.length; i++) {
      final wraps =
          running ||
          _openBracket(out.toString()) && _closesFirst(lines[i]) ||
          _expectsMore.hasMatch(lines[i - 1]) ||
          _continues.hasMatch(lines[i]);
      out.write(wraps ? ' ' : '\n');
      out.write(lines[i]);
    }
    return out.toString();
  }

  static bool _openBracket(String s) =>
      math.max(s.lastIndexOf('('), s.lastIndexOf('[')) >
      math.max(s.lastIndexOf(')'), s.lastIndexOf(']'));

  static bool _closesFirst(String s) => s.contains(RegExp(r'^[^(\[]*[)\]]'));

  /// Removes opening brackets that never close, so that they do not swallow the
  /// rest of the list.
  static String _dropLooseBrackets(String s) {
    final open = <int>[];
    for (var i = 0; i < s.length; i++) {
      if (s[i] == '(') open.add(i);
      if (s[i] == ')' && open.isNotEmpty) open.removeLast();
      if (s[i] == '\n') {
        for (final at in open) {
          s = s.replaceRange(at, at + 1, ' ');
        }
        open.clear();
      }
    }
    for (final at in open) {
      s = s.replaceRange(at, at + 1, ',');
    }
    return s;
  }

  static final _expectsMore = RegExp(
    r'(?:[-&/]|\b(?:and|or|of|with|from|contains?))$',
    caseSensitive: false,
  );
  static final _continues = RegExp(
    r'^(?:[&/)\]]|(?:and|or|of|from)\b)',
    caseSensitive: false,
  );

  List<_Node> _split(String s) {
    final nodes = <_Node>[];
    final name = StringBuffer();
    final inner = StringBuffer();
    var depth = 0;

    void flush() {
      final n = name.toString();
      final i = inner.toString();
      name.clear();
      inner.clear();
      if (n.trim().isEmpty && i.trim().isEmpty) return;
      nodes.add(_Node(n, i.trim().isEmpty ? const [] : _split(i)));
    }

    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(') {
        if (depth > 0) inner.write(c);
        depth++;
      } else if (c == ')') {
        if (depth == 0) continue;
        depth--;
        if (depth > 0) {
          inner.write(c);
        } else {
          inner.write(',');
          name.write(' ');
        }
      } else if (depth > 0) {
        inner.write(c);
      } else if (',;•·|\n'.contains(c) && !_isDecimal(s, i)) {
        flush();
      } else if (c == '.' && _endsSentence(s, i)) {
        flush();
      } else {
        name.write(c);
      }
    }
    flush();
    return nodes;
  }

  static bool _isDecimal(String s, int i) =>
      s[i] == ',' &&
      i > 0 &&
      i + 1 < s.length &&
      _digit(s[i - 1]) &&
      _digit(s[i + 1]);

  static bool _digit(String c) =>
      c.compareTo('0') >= 0 && c.compareTo('9') <= 0;

  static final _abbreviation = RegExp(r'(?:\bno|\bvit|\bapprox|\b[a-z])$');

  static bool _endsSentence(String s, int i) {
    if (i + 1 < s.length && !RegExp(r'\s').hasMatch(s[i + 1])) {
      // "Cocoa butter.Cocoa mass"
      return i > 2 &&
          RegExp(
            r'^[a-z]{3}\.[A-Z][a-z]',
          ).hasMatch(s.substring(i - 3, math.min(s.length, i + 3)));
    }
    return !_abbreviation.hasMatch(s.substring(0, i).toLowerCase());
  }

  static final _lead = RegExp(
    r'^\s*(?:and|or|contains?|containing|including|includes|from|'
    r'derived from|made (?:from|with)|of|with|source of|plus)\s+',
    caseSensitive: false,
  );

  static final _joiner = RegExp(
    r'^(?:and|or|from|of|with|contains?|including|includes)$',
    caseSensitive: false,
  );

  /// Remarks inside brackets that are not ingredients.
  static final _remark = RegExp(
    r'^\s*(?:as|for|to|an?|added|used|which|preserves?|retains?|see|not)\b',
    caseSensitive: false,
  );

  static const _unit =
      r'(?:g|gm|gms|grams?|kg|mg|ml|l|lit(?:er|re)s?|oz|ounces?|lbs?|pounds?|'
      r'tbsps?|tablespoons?|tsps?|teaspoons?|cups?|pieces?|pcs?|cans?|tins?|'
      r'cloves?|slices?|pinch(?:es)?|sprigs?|handfuls?|bunch(?:es)?|packets?|'
      r'sticks?)';
  static const _amount = r'(?:\d+(?:\s*[.,/\-]\s*\d+)?|[½¼¾⅓⅔]|\d+\s*[½¼¾⅓⅔])';

  /// "1 tbsp", "250 gm", "a pinch" and "to taste" in recipes.
  static final _quantity = RegExp(
    '^\\W*(?:$_amount\\s*$_unit|an?\\s+$_unit)\\b\\.?\\s*(?:of\\b)?|'
    '[\\s\\-–—:]*(?<![a-z0-9])(?:$_amount\\s*$_unit|an?\\s+(?:pinch|handful|few))'
    '\\s*\$|'
    r'[\s\-–—,]*\b(?:to taste|as (?:needed|required)|optional)\s*$',
    caseSensitive: false,
  );

  static String _clean(String raw) => raw
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(_quantity, ' ')
      .replaceAll(RegExp(r'^[\s.:\-–—/]+|[\s.:\-–—/]+$'), '')
      .replaceFirst(_lead, '')
      .trim();

  /// "Chicken (breast cubes) (boneless)": the cut, not another ingredient.
  static final _cut = RegExp(
    r'^(?:\s*(?:boneless|skinless|breasts?|thighs?|legs?|wings?|cubes?|cubed|'
    r'diced|chopped|sliced|minced|crushed|grated|peeled|boiled|cooked|fresh|'
    r'frozen|large|small|medium|finely|thinly|roughly|pieces?|whole|or|and|'
    r'\d+(?:\s*-\s*\d+)?(?=\s*-?\s*inch)|inch|size)\b)+\s*$',
    caseSensitive: false,
  );

  static final _bareNumber = RegExp(r'^\d{3,4}\s?[a-h]?(?:\s?\(?i{1,3}\)?)?$');

  void _emit(_Node node, List<String> out, {required bool inAdditiveClass}) {
    var name = _clean(node.name);
    var children = node.children;

    // "Emulsifier: soy lecithin" reads like "Emulsifier (soy lecithin)".
    final colon = name.indexOf(':');
    if (colon > 0) {
      final left = name.substring(0, colon);
      final right = _clean(name.substring(colon + 1));
      final head = catalog.lookup(left);
      final label = head?.compound == CompoundKind.classLabel;
      if (right.isNotEmpty) {
        if (children.isEmpty || label) {
          _emit(_Node(right, children), out, inAdditiveClass: label);
          if (!label) _emit(_Node(left, const []), out, inAdditiveClass: false);
          return;
        }
        name = right;
      }
    }

    if (inAdditiveClass && _bareNumber.hasMatch(name.toLowerCase())) {
      name = 'E$name';
    }
    if (name.isEmpty || _joiner.hasMatch(name)) {
      for (final c in children) {
        _emit(c, out, inAdditiveClass: inAdditiveClass);
      }
      return;
    }

    children = [
      for (final c in children)
        if (!_remark.hasMatch(c.name) &&
            !_cut.hasMatch(c.name) &&
            !_scrap(c.name))
          c,
    ];
    final record = catalog.lookup(_classNumber(name));
    name = _classNumber(name);

    if (children.isEmpty) {
      _emitName(name, record, out);
      return;
    }

    // "Lecithin (soya)" and "Gelatin (beef)" name one ingredient.
    if (children.length == 1 &&
        children.single.children.isEmpty &&
        record?.compound != CompoundKind.classLabel) {
      final child = _clean(children.single.name);
      for (final joined in ['$child $name', '$name $child']) {
        final hit = catalog.lookup(joined);
        if (hit != null &&
            hit.id != record?.id &&
            hit.compound == CompoundKind.none) {
          out.add(joined);
          return;
        }
      }
    }

    final kind = record?.compound ?? CompoundKind.none;
    final isLabel = kind == CompoundKind.classLabel;
    final replaced =
        isLabel ||
        (children.length > 1 &&
            (kind == CompoundKind.compound ||
                (record == null && _looksCompound(name))));
    if (!replaced) _emitName(name, record, out);

    final lastWord = name.split(' ').last;
    for (final c in children) {
      var childName = _clean(c.name);
      // "Citric acid (330)" gives the E-number without the E.
      if (_bareNumber.hasMatch(childName) &&
          catalog.byENumber('E$childName') != null) {
        childName = 'E$childName';
        if (record != null && catalog.lookup(childName)!.id == record.id) {
          continue;
        }
        if (c.children.isEmpty) {
          out.add(childName);
          continue;
        }
      }
      final childRecord = catalog.lookup(childName);
      if (!isLabel &&
          c.children.isEmpty &&
          (childRecord == null || _isOil(lastWord))) {
        // "Vegetable oils (sunflower, corn)" means sunflower oil, corn oil.
        final joined = '$childName $lastWord';
        if (catalog.lookup(joined) != null) {
          out.add(joined);
          continue;
        }
      }
      // "Potassium sorbate (preservative)" adds nothing new.
      if (!replaced &&
          c.children.isEmpty &&
          childRecord?.compound == CompoundKind.classLabel) {
        continue;
      }
      // "Soya lecithin (E322)" and "Citric acid (E330)" repeat the parent.
      if (!replaced &&
          childRecord != null &&
          (childRecord.id == record?.id ||
              childRecord.id == record?.refinesId)) {
        continue;
      }
      _emit(c, out, inAdditiveClass: isLabel || inAdditiveClass);
    }
  }

  static bool _isOil(String word) =>
      const {'oil', 'oils', 'fat', 'fats'}.contains(word.toLowerCase());

  static final _trailingNumber = RegExp(r'^(.*\D)\s(\d{3,4}\s?[a-h]?)$');

  /// "Emulsifier 471" becomes "Emulsifier E471".
  String _classNumber(String name) {
    final m = _trailingNumber.firstMatch(name);
    if (m == null) return name;
    final head = catalog.lookup(m[1]!);
    return head?.compound == CompoundKind.classLabel
        ? '${m[1]!.trim()} E${m[2]}'
        : name;
  }

  static final _compoundTail = RegExp(
    r'\b(?:seasoning|filling|coating|sauce|mix|blend|topping|dough|premix|'
    r'base|pieces|crumbs|crust|icing|glaze|sprinkles|layer|spread|paste|'
    r'biscuits?|cookies?|sachet|marinade|center|centre|cream|inclusions|concentrates?|'
    r'extracts|juices)$',
    caseSensitive: false,
  );

  static bool _looksCompound(String name) => _compoundTail.hasMatch(name);

  void _emitName(String name, IngredientRecord? record, List<String> out) {
    if (record != null) {
      out.add(name);
      return;
    }
    // "Salt and pepper", but only when both sides are known by themselves.
    final parts = name
        .split(
          RegExp(r'\s+(?:and|or|&)\s+|\s*&\s*|\s*/\s*', caseSensitive: false),
        )
        .map(_clean)
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length > 1) {
      // "Sunflower or safflower oil" means sunflower oil or safflower oil.
      final kind = parts.last.split(' ').last;
      if (_isOil(kind)) {
        for (var i = 0; i < parts.length - 1; i++) {
          final joined = '${parts[i]} $kind';
          if (catalog.lookup(joined) != null) parts[i] = joined;
        }
      }
      final known = [for (final p in parts) catalog.lookup(p) != null];
      if (known.any((k) => k)) {
        out.addAll(parts);
        return;
      }
    }
    // Skip stray symbols and single letters left by OCR.
    final n = Normalizer.normalize(name);
    if (n.length < 2 || RegExp(r'^[\d ]{1,2}$').hasMatch(n)) return;
    out.add(name);
  }

  static List<String> _dedupe(List<String> names) {
    final seen = <String>{};
    return [
      for (final n in names)
        if (seen.add(Normalizer.normalize(n))) n,
    ];
  }
}

class _Node {
  const _Node(this.name, this.children);
  final String name;
  final List<_Node> children;
}
