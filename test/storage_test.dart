import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/data/ingredient_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

void main() {
  test('remembers the chosen language', () async {
    final repository = await openTestRepository();
    expect(await repository.language(), isNull);
    await repository.saveLanguage('ur');
    await repository.saveLanguage('en');
    expect(await repository.language(), 'en');
  });

  test('an update keeps earlier findings and adds settings', () async {
    sqfliteFfiInit();
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    addTearDown(db.close);
    await IngredientRepository.upgradeLearnedSchema(db, 0, 1);
    await db.insert('learned', {
      'alias': 'x',
      'name': 'x',
      'identity_url': 'https://www.wikidata.org/wiki/Q1',
      'verified_on': '2026-12-22',
    });
    await IngredientRepository.upgradeLearnedSchema(db, 1, 2);
    expect(await db.query('learned'), hasLength(1));
    expect(await db.query('setting'), isEmpty);
  });
}
