/// Turns label text into a comparable key. The database builder uses the same
/// function, so stored aliases and scanned text always agree.
class Normalizer {
  Normalizer._();

  static const _folds = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'æ': 'ae',
    'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i',
    'î': 'i', 'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o',
    'ö': 'o', 'ø': 'o', 'œ': 'oe', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
    'ý': 'y', 'ÿ': 'y', 'ß': 'ss', 'ğ': 'g', 'ş': 's', 'ı': 'i', //
    'α': 'alpha', 'β': 'beta', 'γ': 'gamma', 'δ': 'delta',
  };

  static const _words = {
    'colour': 'color', 'colours': 'colors', 'colouring': 'coloring',
    'colourings': 'colorings', 'flavour': 'flavor', 'flavours': 'flavors',
    'flavouring': 'flavoring', 'flavourings': 'flavorings',
    'flavoured': 'flavored', 'fibre': 'fiber', 'yoghurt': 'yogurt',
    'aluminium': 'aluminum', 'soya': 'soy', 'gelatine': 'gelatin',
    'glycerine': 'glycerin', 'caesin': 'casein', 'whisky': 'whiskey',
    'chilli': 'chili', 'chillies': 'chilies', 'stabiliser': 'stabilizer',
    'stabilisers': 'stabilizers', 'stabilising': 'stabilizing',
    'hydrolysed': 'hydrolyzed', 'hydrolysate': 'hydrolyzate',
    'autolysed': 'autolyzed', 'pasteurised': 'pasteurized',
    'pregelatinised': 'pregelatinized', 'caramelised': 'caramelized',
    'demineralised': 'demineralized', 'oxidised': 'oxidized',
    'iodised': 'iodized', 'alkalised': 'alkalized', 'mould': 'mold',
    'saltpetre': 'saltpeter', 'haemoglobin': 'hemoglobin', //
  };

  /// Matches E471, E 471, E-150d, INS 322(i) and similar forms.
  static final _eNumber = RegExp(
    r'\b(?:e|ins)[\s.\-]*(?:no[\s.]*)?([0-9][0-9lio]{2,3})\s*([a-h])?\s*'
    r'(?:\(\s*(?:i{1,3}|iv|v|vi{0,2})\s*\))?(?![0-9a-z])',
  );

  static String normalize(String input) {
    var s = input.toLowerCase();
    final folded = StringBuffer();
    for (final ch in s.split('')) {
      folded.write(_folds[ch] ?? ch);
    }
    s = folded.toString();
    s = s.replaceAllMapped(_eNumber, (m) {
      final digits = m[1]!
          .replaceAll('l', '1')
          .replaceAll('i', '1')
          .replaceAll('o', '0');
      return ' e$digits${m[2] ?? ''} ';
    });
    s = s
        .replaceAll('&', ' and ')
        .replaceAll(RegExp("['\u2018\u2019\u02bc`\u00b4]"), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return s
        .split(' ')
        .map((w) => _words[w] ?? _sulph(w))
        .where((w) => w.isNotEmpty)
        .join(' ');
  }

  static String _sulph(String w) =>
      w.contains('sulph') ? w.replaceAll('sulph', 'sulf') : w;

  static final _eToken = RegExp(r'^e([0-9]{3,4})([a-h])?$');

  /// True for a normalised token such as "e471" or "e150d".
  static bool isENumber(String token) => _eToken.hasMatch(token);

  /// "e150d" becomes "e150". Returns null when there is no suffix.
  static String? eNumberBase(String token) {
    final m = _eToken.firstMatch(token);
    return m == null || m[2] == null ? null : 'e${m[1]}';
  }

  /// Word-order independent key, so "acid citric" matches "citric acid".
  static String sortedKey(String normalized) {
    final words =
        normalized
            .split(' ')
            .where((w) => w != 'of' && w != 'from' && w != 'and')
            .toList()
          ..sort();
    return words.join(' ');
  }
}
