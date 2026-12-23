import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/catalog.dart';
import 'package:halal_ingredient_checker/core/layout.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/core/parser.dart';

import 'support.dart';

/// Positions and misreadings follow what ML Kit returned for real photos.
void main() {
  late IngredientCatalog catalog;
  late LabelLayout layout;

  setUpAll(() async {
    catalog = await loadTestCatalog();
    layout = LabelLayout(catalog);
  });

  LabelArea find(List<TextLine> lines) =>
      layout.find(PhotoText(width: 3000, height: 4000, lines: lines));
  ParsedLabel parse(String text) =>
      IngredientParser(catalog, scanned: true).parse(text);
  List<String> names(List<TextLine> lines) =>
      parse(find(lines).text).ingredients;

  group('finding the list', () {
    final recipe = [
      line('C % recipes.example/chicken-tikka/', 90, 115, height: 90),
      line('14 Ingredients of Tando', 606, 594, height: 220, width: 2380),
      line('Tikka', 581, 858, height: 160, width: 550),
      line('Chicken - 250 gm (Breast Cubes) (Boneless)', 706, 1173, height: 98),
      line('Ginger Garlic Paste - 1 tbsp', 718, 1337, height: 98),
      line('Lemon Juice [', 685, 1501, height: 96),
      line('Turmeric Powder [e YJI] - 1/2 tsp', 688, 1659, height: 98),
      line('Cumin Powder RI Y3S -1 tsp', 717, 1820, height: 98),
      line('O Red Food Colour - a pinch', 640, 1974, height: 98),
      line('Oil [ - 1 tbsp', 707, 2139, height: 98),
      line('Salt to taste', 695, 2303, height: 98),
      line('-1 tbsp', 1432, 1525, height: 90),
      line('Greek Yogurt - 1 tbsp', 715, 2459, height: 98),
      line('Estimated Calories:767', 572, 2610, height: 98),
      line('1; Steps for Tandoori Ch', 627, 2790, height: 220, width: 2260),
      line('Chili Powder, Turmeric powder, Cumin powder,', 721, 3404),
    ];

    test('a recipe with one ingredient on each line', () {
      expect(names(recipe), [
        'Chicken', 'Ginger Garlic Paste', 'Lemon Juice', 'Turmeric Powder',
        'Cumin Powder', 'Red Food Colour', 'Oil', 'Salt', 'Greek Yogurt', //
      ]);
    });

    test('the order of the lines does not matter', () {
      final shuffled = [...recipe]..shuffle(math.Random(1));
      expect(names(shuffled), names(recipe));
    });

    test('a photo taken at an angle', () {
      for (final degrees in [-20, 8, 90]) {
        final a = degrees * math.pi / 180;
        math.Point<double> turn(math.Point<double> p) => math.Point(
          p.x * math.cos(a) - p.y * math.sin(a),
          p.x * math.sin(a) + p.y * math.cos(a),
        );
        final turned = [
          for (final l in recipe)
            TextLine(l.text, [for (final p in l.corners) turn(p)]),
        ];
        expect(names(turned), names(recipe), reason: '$degrees degrees');
      }
    });

    test('leaves out the address and what the chocolate contains', () {
      final area = find([
        line('CUSTOMER SERVICES:', 410, 2860, height: 50),
        line('IE: MARS FOODS LTD., PO BOX 1,', 410, 2920, height: 50),
        line('Ingredients', 1260, 1740, height: 100),
        line('Sugar, Desiccated Coconut, Cocoa', 370, 1940, height: 90),
        line('Butter, Cocoa Mass, Whey', 370, 2050, height: 90),
        line(
          'Permeate (Milk), Emulsifiers (Soya Lecithin,',
          370,
          2160,
          height: 90,
        ),
        line('E471), Palm Fat, Salt.', 370, 2270, height: 90),
        line(
          'Milk Chocolate contains Milk Solids 14% minimum.',
          370,
          2380,
          height: 90,
        ),
        line(
          'Milk Chocolate contains Vegetable Fats in addition to',
          370,
          2490,
          height: 90,
        ),
        line('Cocoa Butter.', 370, 2600, height: 90),
        line('FOR BEST BEFORE DATE', 1930, 3050, height: 50),
      ]);
      expect(area.kind, AreaKind.heading);
      final label = parse(area.text);
      expect(label.ingredients, [
        'Sugar', 'Desiccated Coconut', 'Cocoa Butter', 'Cocoa Mass',
        'Whey Permeate', 'Milk', 'Soya Lecithin', 'E471', 'Palm Fat',
        'Salt', //
      ]);
      expect(label.ignored, contains('Milk Solids 14% minimum'));
    });

    test('a list without a heading, beside other text', () {
      final area = find([
        line('Log in or sign up to connect with friends', 0, 3300, height: 100),
        line('1 Piece Cucumber', 1400, 1250, height: 90),
        line('1 Piece Apple', 1400, 1370, height: 90),
        line('3 Pieces Boiled Egg', 1400, 1490, height: 90),
        line('White Pepper', 1400, 2900, height: 130),
        line('Bacon & Lettuce', 1400, 3050, height: 130),
      ]);
      expect(area.kind, AreaKind.guess);
      expect(parse(area.text).ingredients, [
        'Cucumber', 'Apple', 'Boiled Egg', 'White Pepper', 'Bacon',
        'Lettuce', //
      ]);
    });

    test('two columns are not mixed', () {
      expect(
        names([
          line('INGREDIENTS: Sugar,', 100, 100),
          line('Heat for 5 min', 900, 100),
          line('gelatin, salt', 100, 145),
          line('with pork chops', 900, 145),
        ]),
        ['Sugar', 'gelatin', 'salt'],
      );
    });

    test('the English list among several languages', () {
      expect(
        names([
          line('Ingrédients: sucre, eau, farine de blé.', 100, 100),
          line('Ingredients: sugar, water, wheat flour.', 100, 145),
        ]),
        ['sugar', 'water', 'wheat flour'],
      );
    });

    test('a misread heading', () {
      for (final heading in ['lngredients', 'NGREDIENTS', 'INGRED ENTS']) {
        expect(
          find([line('$heading: sugar, salt', 100, 100)]).kind,
          AreaKind.heading,
          reason: heading,
        );
      }
    });

    test('the better of two readings is used', () {
      PhotoText photo(String text) =>
          PhotoText(width: 1000, height: 1000, lines: [line(text, 10, 10)]);
      final poor = photo('Ingredients: sgr, wtr, salt');
      final good = photo('Ingredients: sugar, water, salt');
      expect(layout.best([poor, good]).$1, good);
      expect(layout.best([good, poor]).$1, good);
    });

    test('a nutrition table is not an ingredient list', () {
      final area = find([
        for (final (i, t) in [
          'Nutrition Facts', 'Serving Size: 100g', 'Total Fat 0g',
          'Sodium 0mg', 'Dietary Fiber 0g', 'Sugars 60', 'Protein 0mg',
          '-Iron 0%', //
        ].indexed)
          line(t, 200, 400 + i * 130, height: 90),
      ]);
      expect(area.kind, AreaKind.nutrition);
      expect(find([]).kind, AreaKind.empty);
    });
  });

  group('misread names', () {
    test('small ones are corrected, and the reading is kept', () {
      final label = parse(
        'INGREDIENTS: Potato, Vegetable Oil (Palmolein\n'
        'O1l, ice Bran Oi), Spices & Condiments (Onion Powde\n'
        'Chilil Powde, Spices Extract), lodised Salt, Citric Acid (330).',
      );
      expect(
        [for (final n in label.ingredients) n.toLowerCase()],
        containsAll([
          'potato', 'rice bran oil', 'onion powder', 'chili powder',
          'spices extract', 'iodized salt', 'citric acid', //
        ]),
      );
      expect(
        catalog.assess(label.ingredients).count(HalalStatus.unknown),
        0,
        reason: '${label.ingredients}',
      );
      expect(label.corrected['iodized salt'], 'lodised Salt');
    });

    test('a correction never makes a doubtful name halal', () {
      // Every listed doubtful or haram name, with each letter lost in turn.
      for (final r in catalog.records) {
        if (r.status == HalalStatus.halal) continue;
        final name = r.name.toLowerCase();
        for (var i = 0; i < name.length; i++) {
          final read = name.replaceRange(i, i + 1, '');
          if (catalog.lookup(read) != null) continue;
          final fixed = catalog.correct(read);
          if (fixed == null) continue;
          expect(
            catalog.classify(fixed).status,
            isNot(HalalStatus.halal),
            reason: '$read became $fixed instead of $name',
          );
        }
      }
    });

    test('an E-number does not speak for other words', () {
      expect(
        catalog.classify('some thing nobody ever listed E330').status,
        HalalStatus.unknown,
      );
      expect(catalog.classify('pork extract E300').status, HalalStatus.haram);
    });

    test('a haram word is never set aside', () {
      for (final text in [
        'Sugar. Filling contains lard minimum 5%. Salt',
        'Sugar (HAM), salt',
        'Sugar HAM, salt',
        'Sugar, rum, salt',
      ]) {
        expect(
          catalog.assess(parse(text).ingredients).status,
          HalalStatus.haram,
          reason: text,
        );
      }
    });
  });

  test('a wrapped name in a list by line stays whole', () {
    expect(
      parse(
        'Salt\nPepper and\nPaprika\nMilk (skimmed\nmilk)\nWater',
      ).ingredients,
      hasLength(5),
    );
  });
}
