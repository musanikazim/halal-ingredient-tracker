import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/catalog.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/core/parser.dart';

import 'support.dart';

/// Parser, matcher and assessment, run against the database that ships.
void main() {
  late IngredientCatalog catalog;
  late IngredientParser parser;

  setUpAll(() async {
    catalog = await loadTestCatalog();
    parser = IngredientParser(catalog);
  });

  List<String> parse(String text) => parser.parse(text).ingredients;
  HalalStatus status(String name) => catalog.classify(name).status;
  String? listedAs(String name) => catalog.classify(name).record?.name;

  group('parser', () {
    test('drops the heading, percentages and text after the list', () {
      final label = parser.parse(
        'Tasty Biscuits INGREDIENTS: Wheat flour 62%, sugar, salt (1.2%). '
        'May contain milk.',
      );
      expect(label.ingredients, ['Wheat flour', 'sugar', 'salt']);
      expect(label.ignored, 'May contain milk.');
    });

    test('a phrase inside brackets does not end the list', () {
      expect(
        parse('Cheese (contains: milk), lard. Contains: milk'),
        containsAll(['Cheese', 'lard']),
      );
    });

    test('only a heading starts the list', () {
      final label = parser.parse(
        'Sugar, lard. For allergens, see ingredients in bold.',
      );
      expect(label.ingredients, ['Sugar', 'lard']);
      expect(parse('INGREDIENTS\nsugar, lard'), ['sugar', 'lard']);
      expect(parse('Great ingredients\nIngredients: rice'), ['rice']);
    });

    test('replaces an additive class with what it contains', () {
      expect(parse('Emulsifiers (471, 322), colour: 102'), [
        'E471',
        'E322',
        'E102',
      ]);
    });

    test('keeps a class label that names nothing', () {
      expect(parse('water, emulsifier'), ['water', 'emulsifier']);
    });

    test('names each oil in a group', () {
      expect(parse('Vegetable oils (sunflower, corn)'), [
        'sunflower oils',
        'corn oils',
      ]);
    });

    test('reads one bracketed source as part of the name', () {
      expect(parse('Lecithin (soya)'), ['soya Lecithin']);
      expect(listedAs(parse('Gelatine (pork)').single), 'Pork gelatin');
    });

    test('opens nested brackets', () {
      expect(
        parse(
          'Milk chocolate (sugar, cocoa butter, emulsifier (soy lecithin))',
        ),
        ['sugar', 'cocoa butter', 'soy lecithin'],
      );
    });

    test('joins wrapped lines, and splits plain lists by line', () {
      expect(parse('palm\noil, sea\nsalt'), ['palm oil', 'sea salt']);
      expect(parse('water\nsugar\nsalt'), ['water', 'sugar', 'salt']);
    });

    test('shows a repeated ingredient once', () {
      expect(parse('sugar, salt, Sugar'), ['sugar', 'salt']);
    });

    test('survives broken input', () {
      expect(parse(''), isEmpty);
      expect(parse('((((,,,;;)'), isEmpty);
      expect(parse('sugar (glucose, (salt'), isNotEmpty);
      expect(parse('))) salt'), ['salt']);
    });
  });

  group('matching', () {
    test('finds E-numbers however they are written', () {
      for (final form in ['E471', 'e 471', 'E-471', 'INS 471', 'E47l']) {
        expect(listedAs(form), 'Mono- and diglycerides', reason: form);
      }
    });

    test('finds chemical names, aliases and spelling variants', () {
      expect(listedAs('sodium hydrogen carbonate'), 'Sodium bicarbonate');
      expect(listedAs('baking soda'), 'Sodium bicarbonate');
      expect(listedAs('gelatine'), 'Gelatin');
      expect(listedAs('FD&C Red No. 40'), 'Allura red AC');
    });

    test('a close spelling warns but never clears', () {
      expect(status('gelatn'), HalalStatus.mashbooh);
      final water = catalog.classify('cocoa buter');
      expect(water.status, HalalStatus.unknown);
      expect(water.suggestion?.status, HalalStatus.halal);
      expect(water.explanation, contains('Did the label say'));
    });

    test('alert words catch unlisted names', () {
      expect(status('smoked pork strips'), HalalStatus.haram);
      expect(status('red wine reduction'), HalalStatus.haram);
      expect(status('bacon flavour'), HalalStatus.mashbooh);
    });

    test('alert words never clear, and negations are not haram', () {
      expect(status('pork-free bacon bits'), HalalStatus.unknown);
      expect(status('ginger beer'), HalalStatus.unknown);
      expect(status('turkey ham'), isNot(HalalStatus.haram));
    });

    test('an unlisted name is unknown', () {
      final result = catalog.classify('glorbium');
      expect(result.status, HalalStatus.unknown);
      expect(result.record, isNull);
    });
  });

  group('rulings', () {
    test('haram', () {
      for (final n in ['pork', 'lard', 'wine', 'beer', 'rum', 'blood']) {
        expect(status(n), HalalStatus.haram, reason: n);
      }
    });

    test('depends on the source', () {
      for (final n in ['gelatin', 'E471', 'glycerin', 'rennet', 'whey']) {
        expect(status(n), HalalStatus.mashbooh, reason: n);
      }
    });

    test('authorities disagree', () {
      for (final n in ['E120', 'shellac', 'red wine vinegar']) {
        expect(status(n), HalalStatus.mashbooh, reason: n);
      }
    });

    test('halal', () {
      for (final n in ['water', 'salt', 'rice', 'soy lecithin', 'agar']) {
        expect(status(n), HalalStatus.halal, reason: n);
      }
    });

    test('strict policy: any doubt or condition is mashbooh', () {
      for (final n in ['baking soda', 'tartrazine', 'sugar', 'wheat flour']) {
        final result = catalog.classify(n);
        expect(result.status, HalalStatus.mashbooh, reason: n);
        expect(result.explanation, contains('shown as Mashbooh'), reason: n);
      }
    });
  });

  group('product assessment', () {
    HalalStatus product(List<String> names) => catalog.assess(names).status;

    test('halal only when every ingredient is', () {
      expect(product(['water', 'salt', 'rice']), HalalStatus.halal);
      expect(product(['water', 'glorbium']), HalalStatus.unknown);
      expect(product(['water', 'gelatin']), HalalStatus.mashbooh);
      expect(
        product(['water', 'glorbium', 'gelatin', 'lard']),
        HalalStatus.haram,
      );
      expect(product([]), HalalStatus.unknown);
    });

    test('one bad ingredient in any position blocks halal', () {
      const good = ['water', 'salt', 'rice', 'oats'];
      for (final bad in ['lard', 'gelatin', 'glorbium', 'cocoa buter']) {
        for (var i = 0; i <= good.length; i++) {
          final names = [...good]..insert(i, bad);
          expect(product(names), isNot(HalalStatus.halal), reason: '$names');
        }
      }
    });
  });
}
