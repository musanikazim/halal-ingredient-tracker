import 'package:sqflite/sqflite.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/normalizer.dart';

/// Reads the bundled ingredient database and keeps online findings.
///
/// The bundled database is read-only. Findings from online lookups go into a
/// second file, so an app update can replace the first without losing them.
class IngredientRepository {
  IngredientRepository(this._builtIn, this._learned);

  final Database _builtIn;
  final Database _learned;

  /// Learned ids start above every built-in id.
  static const _learnedOffset = 1000000;

  static const learnedVersion = 2;

  static Future<void> createLearnedSchema(Database db, int version) =>
      upgradeLearnedSchema(db, 0, version);

  static Future<void> upgradeLearnedSchema(
    Database db,
    int from,
    int to,
  ) async {
    if (from < 1 && to >= 1) {
      await db.execute('''
        CREATE TABLE learned(
          id INTEGER PRIMARY KEY AUTOINCREMENT, alias TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL, ingredient_name TEXT, decree_locator TEXT,
          identity_url TEXT NOT NULL, verified_on TEXT NOT NULL)
      ''');
    }
    if (from < 2 && to >= 2) {
      await db.execute(
        'CREATE TABLE setting(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
    }
  }

  /// The language chosen in the app, or null to follow the phone.
  Future<String?> language() async {
    final rows = await _learned.query(
      'setting',
      where: 'key = ?',
      whereArgs: ['language'],
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  Future<void> saveLanguage(String code) => _learned.insert('setting', {
    'key': 'language',
    'value': code,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<IngredientCatalog> loadCatalog() async {
    final evidence = <int, List<Evidence>>{};
    for (final row in await _builtIn.rawQuery('''
        SELECT e.ingredient_id, e.locator, e.position, s.title,
               s.organisation, s.url, s.published
        FROM evidence e JOIN source s ON s.id = e.source_id
        ORDER BY e.rowid''')) {
      evidence
          .putIfAbsent(row['ingredient_id']! as int, () => [])
          .add(
            Evidence(
              title: row['title']! as String,
              organisation: row['organisation']! as String,
              url: row['url']! as String,
              position: row['position']! as String,
              locator: row['locator'] as String?,
              published: row['published'] as String?,
            ),
          );
    }
    final records = [
      for (final row in await _builtIn.query('ingredient'))
        IngredientRecord(
          id: row['id']! as int,
          name: row['name']! as String,
          eNumber: row['e_number'] as String?,
          status: HalalStatus.parse(row['status']! as String),
          explanation: row['explanation']! as String,
          category: row['category']! as String,
          verifiedOn: row['verified_on']! as String,
          compound: CompoundKind.values[row['compound']! as int],
          refinesId: row['refines_id'] as int?,
          concern: Concern.parse(row['concern'] as String?),
          evidence: evidence[row['id']] ?? const [],
        ),
    ];
    final aliases = {
      for (final row in await _builtIn.query('alias'))
        row['alias']! as String: row['ingredient_id']! as int,
    };
    final catalog = IngredientCatalog(records, aliases);
    final decree = await _decreeSource();
    for (final row in await _learned.query('learned')) {
      final record = _toRecord(row, catalog, decree);
      if (record != null) {
        catalog.addLearned(record, row['alias']! as String);
      }
    }
    return catalog;
  }

  /// Entry in the Indonesian exempt list for a CAS number, or null.
  Future<String?> decreeLocator(String cas) async {
    final rows = await _builtIn.query(
      'decree_substance',
      columns: ['locator'],
      where: 'cas = ?',
      whereArgs: [cas],
    );
    return rows.isEmpty ? null : rows.first['locator']! as String;
  }

  /// Saves a verified finding and adds it to [catalog]. Exactly one of
  /// [match] and [decreeLocator] says why the finding has its status.
  Future<IngredientRecord> saveFinding({
    required IngredientCatalog catalog,
    required String input,
    required String name,
    required String identityUrl,
    IngredientRecord? match,
    String? decreeLocator,
    DateTime? now,
  }) async {
    assert((match == null) != (decreeLocator == null));
    final alias = Normalizer.normalize(input);
    await _learned.insert('learned', {
      'alias': alias,
      'name': name,
      'ingredient_name': match?.name,
      'decree_locator': decreeLocator,
      'identity_url': identityUrl,
      'verified_on': (now ?? DateTime.now()).toIso8601String().substring(0, 10),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    final row = (await _learned.query(
      'learned',
      where: 'alias = ?',
      whereArgs: [alias],
    )).first;
    final record = _toRecord(row, catalog, await _decreeSource())!;
    catalog.addLearned(record, alias);
    return record;
  }

  Future<Map<String, Object?>> _decreeSource() async => (await _builtIn.query(
    'source',
    where: 'id = ?',
    whereArgs: ['BPJPH'],
  )).first;

  /// The ruling is looked up by name each time, so a correction in a newer
  /// bundled database also corrects older findings.
  static IngredientRecord? _toRecord(
    Map<String, Object?> row,
    IngredientCatalog catalog,
    Map<String, Object?> decree,
  ) {
    final identity = Evidence(
      title: 'Identity of the substance',
      organisation: 'Wikidata, confirmed by PubChem',
      url: row['identity_url']! as String,
      position: 'Identifies what this name means. It is not a halal ruling.',
    );
    final id = _learnedOffset + (row['id']! as int);
    final name = row['name']! as String;
    final verifiedOn = row['verified_on']! as String;

    final ingredientName = row['ingredient_name'] as String?;
    if (ingredientName != null) {
      final base = catalog.lookup(ingredientName);
      if (base == null) return null;
      return IngredientRecord(
        id: id,
        name: name,
        eNumber: base.eNumber,
        status: base.status,
        explanation: 'Another name for ${base.name}. ${base.explanation}',
        category: base.category,
        verifiedOn: verifiedOn,
        learned: true,
        concern: base.concern,
        evidence: [...base.evidence, identity],
      );
    }
    return IngredientRecord(
      id: id,
      name: name,
      status: HalalStatus.halal,
      explanation:
          'A synthetic or mineral substance on Indonesia\'s list of '
          'materials exempt from halal certification.',
      verifiedOn: verifiedOn,
      learned: true,
      evidence: [
        Evidence(
          title: decree['title']! as String,
          organisation: decree['organisation']! as String,
          url: decree['url']! as String,
          published: decree['published'] as String?,
          position: 'Exempt from halal certification as free of halal risk',
          locator: row['decree_locator'] as String?,
        ),
        identity,
      ],
    );
  }

  Future<void> close() async {
    await _builtIn.close();
    await _learned.close();
  }
}
