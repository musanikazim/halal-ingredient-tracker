import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/catalog.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/core/spoken_names.dart';

import 'support.dart';

void main() {
  late IngredientCatalog catalog;
  late Map<String, String> urdu;
  late SpokenNames names;

  setUpAll(() async {
    final repository = await openTestRepository();
    catalog = await repository.loadCatalog();
    urdu = await repository.loadUrduNames();
    names = SpokenNames(catalog, urdu);
  });

  List<String> read(String text) => [
    for (final item in names.read(text))
      item.english == null ? '?${item.heard}' : item.name,
  ];

  test('English sentences', () {
    expect(read('sugar and gelatin'), ['sugar', 'gelatin']);
    expect(read('sugar salt soy lecithin'), ['sugar', 'salt', 'soy lecithin']);
    expect(read('is gelatin halal'), ['gelatin']);
    expect(read('Check pork gelatin please.'), ['pork gelatin']);
    expect(read('mono and diglycerides'), ['mono and diglycerides']);
    expect(read('halal'), isEmpty);
  });

  test('E-numbers however they are written', () {
    for (final text in [
      'E471', 'e 471', 'E 4 71', 'e four seven one', 'E-471', //
      'ای ۴۷۱', 'ای 471', 'ای چار سات ایک', 'ای فور سیون ون',
    ]) {
      final items = names.read(text);
      expect(items, hasLength(1), reason: text);
      expect(catalog.lookup(items.single.name)?.eNumber, 'E471', reason: text);
    }
  });

  test('Urdu sentences', () {
    expect(read('چینی'), ['sugar']);
    expect(read('چینی اور نمک'), ['sugar', 'salt']);
    expect(read('چینی، نمک، پانی'), ['sugar', 'salt', 'water']);
    expect(read('چینی نمک پانی'), ['sugar', 'salt', 'water']);
    expect(read('کیا جیلاٹن حلال ہے؟'), ['gelatin']);
    expect(read('سور کی چربی'), ['lard']);
    expect(read('گائے کا گوشت'), ['beef']);
  });

  test('vowel marks and Arabic forms of letters do not matter', () {
    expect(read('چِینی'), ['sugar']);
    expect(read('چيني'), ['sugar']);
    expect(read('دودھ'), read('دوده'));
  });

  test('a phrase that is only partly known is not cleared', () {
    expect(read('آلو کی چٹنی'), ['?آلو کی چٹنی']);
    // The warning is kept beside the phrase.
    expect(read('سور کا سالن'), ['?سور کا سالن', 'pork']);
    expect(read('جیلاٹن کے بغیر'), ['?جیلاٹن کے بغیر']);
  });

  test('a near spelling may warn but never clears', () {
    expect(read('جیلاٹنن'), ['gelatin']);
    for (final MapEntry(key: name, value: english) in urdu.entries) {
      if (catalog.lookup(english)!.status == HalalStatus.halal) continue;
      for (var i = 0; i < name.length; i++) {
        final typo = name.substring(0, i) + name.substring(i + 1);
        if (urdu.containsKey(SpokenNames.normalizeUrdu(typo))) continue;
        final halal =
            catalog.assess(names.read(typo).map((item) => item.name)).status ==
            HalalStatus.halal;
        if (names.read(typo).isEmpty) continue;
        expect(halal, isFalse, reason: '$name read as $typo');
      }
    }
  });

  test('every Urdu name reaches the entry it stands for', () {
    urdu.forEach((spoken, english) {
      final items = names.read(spoken);
      expect(items.map((i) => i.name), [english], reason: spoken);
      expect(catalog.lookup(english), isNotNull, reason: english);
    });
  });

  test('a fully listed guess comes before one that is not', () {
    final (best, others) = names.choose(['wheat flower', 'wheat flour']);
    expect(best.single.name, 'wheat flour');
    expect(others, isEmpty);
    expect(names.choose(['', ' ']).$1, isEmpty);
  });

  test('names in another script stay in the assessment as Unknown', () {
    final product = catalog.assess(['water', 'چینی']);
    expect(product.items, hasLength(2));
    expect(product.status, HalalStatus.unknown);
  });
}
