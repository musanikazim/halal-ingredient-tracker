import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../tool/build_database.dart' as tool;
import 'support.dart';

/// Checks the shipped database itself.
void main() {
  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    db = await databaseFactoryFfi.openDatabase(
      '${Directory.current.path}/assets/ingredients.db',
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
  });
  tearDownAll(() => db.close());

  Future<List<Object?>> names(String sql) async => [
    for (final row in await db.rawQuery(sql)) row.values.first,
  ];

  test('ships the strict policy', () async {
    expect(await names("SELECT value FROM meta WHERE key='policy'"), [
      'strict',
    ]);
  });

  test('every ruling has evidence, and Unknown has none', () async {
    expect(
      await names('''
        SELECT name FROM ingredient i WHERE (status = 'unknown') =
          EXISTS(SELECT 1 FROM evidence e WHERE e.ingredient_id = i.id)'''),
      isEmpty,
    );
  });

  test('nothing halal rests on doubtful evidence', () async {
    expect(
      await names('''
        SELECT i.name FROM ingredient i
        JOIN evidence e ON e.ingredient_id = i.id
        WHERE i.status = 'halal' AND (e.position LIKE '%doubtful%'
          OR e.position LIKE '%must be checked%'
          OR e.position LIKE '%haram%')'''),
      isEmpty,
    );
  });

  test('low risk is never given where a source says haram', () async {
    final low = [
      for (final c in Concern.values)
        if (c.risk == Risk.low) "'${c.name}'",
    ].join(',');
    expect(
      await names('''
        SELECT i.name FROM ingredient i
        JOIN evidence e ON e.ingredient_id = i.id
        WHERE i.concern IN ($low) AND (e.position LIKE '%haram%'
          OR e.position LIKE '%non-halal%')'''),
      isEmpty,
    );
  });

  test('texts, dates and links are filled in', () async {
    expect(
      await names('''
        SELECT name FROM ingredient WHERE trim(explanation) = ''
          OR trim(category) = '' OR verified_on NOT GLOB '20??-??-??' '''),
      isEmpty,
    );
    expect(
      await names("SELECT id FROM source WHERE url NOT LIKE 'https://%'"),
      isEmpty,
    );
  });

  test('every alias finds its own record', () async {
    final catalog = await loadTestCatalog();
    final wrong = <String>[];
    for (final row in await db.query('alias')) {
      final alias = row['alias']! as String;
      if (catalog.lookup(alias)?.id != row['ingredient_id']) wrong.add(alias);
    }
    expect(wrong, isEmpty);
  });

  group('decide', () {
    HalalStatus decide(List<String> claims, {bool strict = true}) =>
        tool.decide([
          for (final c in claims)
            tool.Claim(c.split('=')[0], '', c.split('=')[1]),
        ], strict: strict);

    test('strict', () {
      expect(decide([]), HalalStatus.unknown);
      expect(decide(['BPJPH=A']), HalalStatus.halal);
      expect(decide(['BPJPH=A', 'SMIIC24=D']), HalalStatus.mashbooh);
      expect(decide(['BPJPH=A', 'L_SUGAR=C']), HalalStatus.mashbooh);
      expect(decide(['L_SUGAR=C']), HalalStatus.mashbooh);
      expect(decide(['MS1500=H']), HalalStatus.haram);
      expect(decide(['AHF=H', 'MUI=A']), HalalStatus.mashbooh);
      expect(decide(['AHF=H', 'MUIS=D']), HalalStatus.mashbooh);
    });

    test('balanced differs only on lone doubt and conditions', () {
      expect(
        decide(['BPJPH=A', 'SMIIC24=D'], strict: false),
        HalalStatus.halal,
      );
      expect(
        decide(['BPJPH=A', 'MUIS=D'], strict: false),
        HalalStatus.mashbooh,
      );
    });
  });
}
