import 'catalog.dart';
import 'models.dart';
import 'normalizer.dart';

class ParsedLabel {
  const ParsedLabel(this.ingredients, {this.ignored = ''});

  /// Individual ingredient names in label order.
  final List<String> ingredients;

  /// Text after the ingredient list, such as "May contain traces of nuts".
  final String ignored;
}

/// Splits label text into individual ingredients. Knows about nested
/// brackets, additive classes ("Emulsifier: E471"), percentages and the text
/// that usually surrounds an ingredient list.
class IngredientParser {
  const IngredientParser(this.catalog);

  final IngredientCatalog catalog;

  /// "Ingredients:" anywhere, or the bare word at the start of a line. The
  /// word in running text ("see ingredients in bold") is not a heading.
  static final _header = RegExp(
    r'\bingredients?(?:\s+list)?\s*[:;]\s*|'
    r'^\s*ingredients?(?:\s+list)?\b\s*[.\-]?\s*',
    caseSensitive: false,
    multiLine: true,
  );

  static const _allergens =
      r'(?:milk|wheat|soy|soya|eggs?|gluten|nuts?|peanuts?|tree nuts?|sesame|'
      r'fish|shellfish|barley|oats|celery|mustard|sulphites|sulfites)';

  /// The start of text that is not part of the ingredient list.
  static final _end = RegExp(
    r'(?:\bmay (?:also )?contain\b|\ballerg(?:y|en|ens|ies)\b|'
    r'\bcontains\s*:|(?<=[.\n]\s{0,3})contains\s+'
    '$_allergens'
    r'\b|\bnutrition(?:al)?\s+(?:facts|information|value)|'
    r'\bbest before\b|\buse by\b|\bexpiry\b|\bstore in\b|\bstorage\b|'
    r'\bkeep (?:refrigerated|in a cool)|\bnet (?:wt|weight)\b|'
    r'\b(?:manufactured|distributed|produced|packed|imported|made) '
    r'(?:by|in|for|on)\b|\bproduct of\b|\bdirections\b|'
    r'\bfor allergens\b|\bsee ingredients in bold\b|\bserving size\b|'
    r'\bsuitable for\b)',
    caseSensitive: false,
  );

  static final _percent = RegExp(
    r'\(?\s*(?:min(?:imum)?\.?|max\.?|<|>|~)?\s*\d+(?:[.,]\d+)?\s*%\s*'
    r'(?:min\.?|max\.?)?\s*\)?',
    caseSensitive: false,
  );

  static final _lessThan = RegExp(
    r'\b(?:and\s+)?(?:contains?\s+)?(?:less than\s*)?\d*\s*%?\s*'
    r'(?:or less|less than)\s*(?:\d+\s*%)?\s*(?:of)?\s*'
    r'(?:each of\s*)?(?:the following)?\s*[:\-]?\s*',
    caseSensitive: false,
  );

  ParsedLabel parse(String text) {
    var s = text.replaceAll('\r', '\n').replaceAll('\u00ad', '');
    final header = _header.firstMatch(s);
    if (header != null) s = s.substring(header.end);

    var ignored = '';
    final end = _endOfList(s);
    if (end > 0) {
      ignored = s.substring(end).replaceAll(RegExp(r'\s+'), ' ').trim();
      s = s.substring(0, end);
    }

    s = _joinLines(s)
        .replaceAll(_lessThan, ', ')
        .replaceAll(_percent, ' ')
        .replaceAll(RegExp(r'[*†‡^°®™"“”_]'), ' ')
        .replaceAll(RegExp(r'\band\s*/\s*or\b', caseSensitive: false), ',')
        .replaceAll(RegExp(r'[\[{]'), '(')
        .replaceAll(RegExp(r'[\]}]'), ')');

    final out = <String>[];
    for (final node in _split(s)) {
      _emit(node, out, inAdditiveClass: false);
    }
    return ParsedLabel(_dedupe(out), ignored: ignored);
  }

  /// Where the ingredient list stops, or -1. A phrase inside brackets, as in
  /// "cheese (contains: milk), lard", does not stop it.
  static int _endOfList(String s) {
    for (final m in _end.allMatches(s)) {
      final before = s.substring(0, m.start);
      final open = RegExp(r'[(\[{]').allMatches(before).length;
      final closed = RegExp(r'[)\]}]').allMatches(before).length;
      if (m.start > 0 && open <= closed) return m.start;
    }
    return -1;
  }

  /// OCR and pasted labels wrap lines anywhere. A line break separates
  /// ingredients only when the text uses no commas or semicolons at all.
  static String _joinLines(String s) {
    final wrapped = s.replaceAll(RegExp(r'(?<=[a-z])-\s*\n\s*(?=[a-z])'), '-');
    final hasDelimiters = RegExp(r'[,;•·|]').hasMatch(wrapped);
    return wrapped.replaceAll(RegExp(r'\s*\n\s*'), hasDelimiters ? ' ' : ', ');
  }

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
      } else if (',;•·|'.contains(c) && !_isDecimal(s, i)) {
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
    if (i + 1 < s.length && !RegExp(r'\s').hasMatch(s[i + 1])) return false;
    return !_abbreviation.hasMatch(s.substring(0, i).toLowerCase());
  }

  static final _lead = RegExp(
    r'^\s*(?:and|or|contains?|containing|including|includes|from|'
    r'derived from|made (?:from|with)|of|with|source of|plus)\s+',
    caseSensitive: false,
  );

  /// Remarks inside brackets that are not ingredients.
  static final _remark = RegExp(
    r'^\s*(?:as|for|to|an?|added|used|which|preserves?|retains?|see|not)\b',
    caseSensitive: false,
  );

  static String _clean(String raw) => raw
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.:\-–—/]+|[\s.:\-–—/]+$'), '')
      .replaceFirst(_lead, '')
      .trim();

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
    if (name.isEmpty) {
      for (final c in children) {
        _emit(c, out, inAdditiveClass: inAdditiveClass);
      }
      return;
    }

    children = [
      for (final c in children)
        if (!_remark.hasMatch(c.name)) c,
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
      final childName = _clean(c.name);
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
    r'biscuits?|cookies?|center|centre|cream|inclusions|concentrates?|'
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
        .split(RegExp(r'\s+(?:and|or|&)\s+|\s*&\s*|\s*/\s*'))
        .map(_clean)
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length > 1) {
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
