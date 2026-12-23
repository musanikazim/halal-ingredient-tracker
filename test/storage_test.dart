import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/data/ingredient_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('an update keeps earlier findings and drops the old settings', () async {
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
    // As version 1.1 left it.
    await db.execute('CREATE TABLE setting(key TEXT PRIMARY KEY, value TEXT)');
    await IngredientRepository.upgradeLearnedSchema(db, 2, 3);
    expect(await db.query('learned'), hasLength(1));
    expect(await db.query('sqlite_master', where: "name = 'setting'"), isEmpty);
  });
}
