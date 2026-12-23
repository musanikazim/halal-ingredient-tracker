import 'catalog.dart';
import 'models.dart';

/// One ingredient taken from what the user said.
class SpokenItem {
  const SpokenItem(this.heard, this.english);

  /// The words as the phone wrote them, in English or Urdu.
  final String heard;

  /// The listed English name, or null when nothing listed matches.
  final String? english;

  /// What to check.
  String get name => english ?? heard;
}

/// Turns recognised speech into ingredient names.
///
/// Whatever does not match stays in the list and becomes Unknown. It is never
/// dropped and never guessed to be halal.
class SpokenNames {
  SpokenNames(this._catalog, this._urdu);

  final IngredientCatalog _catalog;

  /// Normalised Urdu name to English name.
  final Map<String, String> _urdu;

  static const _longestName = 5;

  /// Words between two ingredients.
  static const _joiners = {'and', 'plus', 'اور'};

  /// Words around an ingredient, as in "is gelatin halal".
  static const _fillers = {
    'is', 'are', 'the', 'a', 'check', 'please', 'halal', 'haram', 'this', //
    'کیا', 'ہے', 'ہیں', 'یہ', 'اس', 'میں', 'حلال', 'حرام', 'چیک', 'کرو',
    'کریں', 'بتاو', 'بتائیں',
  };

  /// "Free of" turns the meaning around, so no part is taken out of a phrase
  /// with one of these.
  static const _without = {'free', 'without', 'no', 'فری', 'بغیر', 'بنا'};

  static const _digits = {
    'zero': '0', 'oh': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4',
    'five': '5', 'six': '6', 'seven': '7', 'eight': '8', 'nine': '9', //
    'صفر': '0', 'ایک': '1', 'دو': '2', 'تین': '3', 'چار': '4', 'پانچ': '5',
    'چھ': '6', 'سات': '7', 'آٹھ': '8', 'نو': '9', //
    'زیرو': '0', 'ون': '1', 'ٹو': '2', 'تھری': '3', 'فور': '4', 'فائیو': '5',
    'سکس': '6', 'سیون': '7', 'ایٹ': '8', 'نائن': '9', //
  };

  static final _normalDigits = {
    for (final MapEntry(:key, :value) in _digits.entries)
      normalizeUrdu(key): value,
  };
  static final _normalFillers = {for (final w in _fillers) normalizeUrdu(w)};
  static final _normalJoiners = {for (final w in _joiners) normalizeUrdu(w)};
  static final _normalWithout = {for (final w in _without) normalizeUrdu(w)};

  static const _letters = {
    'ي': 'ی', 'ى': 'ی', 'ئ': 'ی', 'ك': 'ک', 'ه': 'ہ', 'ة': 'ہ', 'ۃ': 'ہ',
    'ۂ': 'ہ', 'ھ': 'ہ', 'آ': 'ا', 'أ': 'ا', 'إ': 'ا', 'ؤ': 'و', 'ں': 'ن', //
  };

  /// One spelling for letters that look or sound alike, without vowel marks.
  static String normalizeUrdu(String text) {
    final out = StringBuffer();
    for (final ch in text.toLowerCase().split('')) {
      final code = ch.codeUnitAt(0);
      if (code >= 0x64b && code <= 0x65f || code == 0x670 || code == 0x640) {
        continue;
      }
      if (code >= 0x660 && code <= 0x669) {
        out.write(code - 0x660);
      } else if (code >= 0x6f0 && code <= 0x6f9) {
        out.write(code - 0x6f0);
      } else if (code == 0x200c || code == 0x200d) {
        out.write(' ');
      } else {
        out.write(_letters[ch] ?? ch);
      }
    }
    return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// The best of several [guesses] at one sentence, and the other guesses that
  /// name something else. The phone's own order counts, but a guess that is
  /// fully listed comes before one that is not.
  (List<SpokenItem>, List<List<SpokenItem>>) choose(List<String> guesses) {
    final seen = <String>{};
    final all = <List<SpokenItem>>[];
    for (final guess in guesses) {
      final items = read(guess);
      if (items.isEmpty) continue;
      if (seen.add(items.map((i) => i.name.toLowerCase()).join('|'))) {
        all.add(items);
      }
    }
    if (all.isEmpty) return (const [], const []);
    bool listed(List<SpokenItem> items) =>
        items.every((i) => i.english != null);
    final best = all.firstWhere(listed, orElse: () => all.first);
    return (
      best,
      [
        for (final items in all)
          if (items != best && listed(items)) items,
      ].take(3).toList(),
    );
  }

  /// The ingredients in one sentence.
  List<SpokenItem> read(String text) {
    final items = <SpokenItem>[];
    for (final part in text.split(RegExp('[,،;؛۔.?؟!]'))) {
      final words = _joinNumbers(
        part.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList(),
      );
      _readPart(words, items);
    }
    return items;
  }

  void _readPart(List<String> words, List<SpokenItem> items) {
    var group = <_Piece>[];
    void close() {
      items.addAll(_finish(group));
      group = [];
    }

    for (var i = 0; i < words.length;) {
      final piece = _longest(words, i);
      if (piece != null) {
        group.add(piece);
        i += piece.words.length;
      } else if (_joins(words[i])) {
        close();
        i++;
      } else {
        group.add(_Piece([words[i]], null));
        i++;
      }
    }
    close();
  }

  static bool _joins(String word) =>
      _normalJoiners.contains(normalizeUrdu(word));

  _Piece? _longest(List<String> words, int start) {
    for (var n = _longestName; n > 0; n--) {
      if (start + n > words.length) continue;
      final part = words.sublist(start, start + n);
      // "Sugar and" is sugar, followed by something else.
      if (n > 1 && (_joins(part.first) || _joins(part.last))) continue;
      final english = _match(part.join(' '));
      if (english != null) return _Piece(part, english);
    }
    return null;
  }

  static final _latin = RegExp('[a-z]', caseSensitive: false);

  String? _match(String heard) {
    if (heard.contains(_latin)) {
      return _catalog.lookup(heard) == null ? null : heard;
    }
    final key = normalizeUrdu(heard);
    final exact = _urdu[key];
    if (exact != null || key.length < 6) return exact;
    // Foreign words have many Urdu spellings. A near miss may warn, but it
    // must never clear an ingredient.
    final near = {
      for (final MapEntry(key: name, value: english) in _urdu.entries)
        if (name.length >= 6 && IngredientCatalog.distance(key, name, 1) <= 1)
          english,
    };
    return near.length == 1 && !_isHalal(near.first) ? near.first : null;
  }

  bool _isHalal(String english) =>
      _catalog.lookup(english)?.status == HalalStatus.halal;

  Iterable<SpokenItem> _finish(List<_Piece> group) sync* {
    bool filler(_Piece p) =>
        p.english == null &&
        _normalFillers.contains(normalizeUrdu(p.words.single));
    while (group.isNotEmpty && filler(group.first)) {
      group.removeAt(0);
    }
    while (group.isNotEmpty && filler(group.last)) {
      group.removeLast();
    }
    if (group.isEmpty) return;
    if (group.every((p) => p.english != null)) {
      yield* group.map((p) => SpokenItem(p.heard, p.english));
      return;
    }
    // Part of the phrase is not listed, so the known words must not speak for
    // the rest. Names that need a warning are kept beside it.
    final phrase = group.map((p) => p.heard).join(' ');
    if (phrase.contains(_latin) && _catalog.lookup(phrase) != null) {
      yield SpokenItem(phrase, phrase);
      return;
    }
    yield SpokenItem(phrase, null);
    final reversed = group.any(
      (p) => p.words.any((w) => _normalWithout.contains(normalizeUrdu(w))),
    );
    if (reversed) return;
    for (final p in group) {
      if (p.english != null && !_isHalal(p.english!)) {
        yield SpokenItem(p.heard, p.english);
      }
    }
  }

  static final _letterE = RegExp(r'^(?:e|ای)-?$', caseSensitive: false);
  static final _number = RegExp(r'^[0-9]+$');

  /// "E 4 71", "e four seven one" and "ای ۴۷۱" all become "E471".
  static List<String> _joinNumbers(List<String> words) {
    final out = <String>[];
    for (var i = 0; i < words.length; i++) {
      if (_letterE.hasMatch(words[i])) {
        final digits = StringBuffer();
        var j = i + 1;
        while (j < words.length && digits.length < 4) {
          final word = normalizeUrdu(words[j]);
          final digit =
              _normalDigits[word] ?? (_number.hasMatch(word) ? word : null);
          if (digit == null) break;
          digits.write(digit);
          j++;
        }
        if (digits.length == 3 || digits.length == 4) {
          out.add('E$digits');
          i = j - 1;
          continue;
        }
      }
      out.add(words[i]);
    }
    return out;
  }
}

class _Piece {
  _Piece(this.words, this.english);
  final List<String> words;
  final String? english;
  String get heard => words.join(' ');
}
