// Builds assets/ingredients.db from the files in data/.
//
//   dart run tool/build_database.dart              strict policy (default)
//   dart run tool/build_database.dart --balanced   see [decide]
//
// The app ships the strict policy: any doubt or condition makes it Mashbooh.
//
// Classifications are never typed in by hand. Each one is worked out from the
// evidence codes in data/ingredients.psv by [decide]. See docs/DATABASE.md.
import 'dart:convert';
import 'dart:io';

import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/core/normalizer.dart';
import 'package:halal_ingredient_checker/core/spoken_names.dart';
import 'package:sqlite3/sqlite3.dart';

/// The date on which every source below was last read.
const verifiedOn = '2026-12-22';
const schemaVersion = 3;

/// A = supports halal, H = haram, D = doubtful, C = halal with a condition.
class Claim {
  Claim(this.source, this.locator, this.verdict);
  final String source;
  final String locator;
  final String verdict;
}

HalalStatus decide(List<Claim> claims, {required bool strict}) {
  bool any(String v) => claims.any((c) => c.verdict == v);
  final haram = any('H');
  final halal = any('A');
  // OIC/SMIIC 24 marks almost every additive doubtful, baking soda included,
  // to make manufacturers prove the source. In the balanced policy that mark
  // yields to an authority that clears the ingredient. In the strict one it
  // does not.
  final doubt = claims.any(
    (c) => c.verdict == 'D' && (strict || c.source != 'SMIIC24'),
  );
  if (haram) {
    return halal || any('D') ? HalalStatus.mashbooh : HalalStatus.haram;
  }
  if (doubt) return HalalStatus.mashbooh;
  if (halal) {
    return strict && any('C') ? HalalStatus.mashbooh : HalalStatus.halal;
  }
  return claims.isEmpty ? HalalStatus.unknown : HalalStatus.mashbooh;
}

const _ms1500Clauses = {
  'slaughter': 'clause 3.5.1.1.1 a',
  'pig': 'clauses 2.4.1 a and 3.5.1.1.1 b',
  'predator': 'clause 3.5.1.1.1 c',
  'raptor': 'clause 3.5.1.1.1 d',
  'pest': 'clause 3.5.1.1.1 e',
  'repulsive': 'clause 3.5.1.1.1 g',
  'human': 'clause 2.3 e',
  'other': 'clause 3.5.1.1.1 i',
  'aquatic': 'clause 3.5.1.1.2',
  'amphibious': 'clause 3.5.1.1.2',
  'plant': 'clause 3.5.1.2',
  'microbe': 'clause 3.5.1.3',
  'mineral': 'clause 3.5.1.4',
  'blood': 'clause 2.4.2 c',
  'khamr': 'clause 2.4.1 f',
};

String? locate(Claim c) {
  if (c.locator.isEmpty) return null;
  if (c.source == 'MS1500') return _ms1500Clauses[c.locator]!;
  if (c.source == 'BPJPH') {
    final n = c.locator.substring(1);
    return 'list ${c.locator[0]}${n.isEmpty ? '' : ', entry $n'}';
  }
  return 'clause ${c.locator}';
}

String describe(Claim c) => switch ((c.source, c.verdict)) {
  ('BPJPH', 'A') => 'Exempt from halal certification as free of halal risk',
  ('BPJPH', _) => 'Exempts a closely related substance',
  ('MS1500', 'A') => 'Halal as a class, unless harmful or intoxicating',
  ('MS1500', 'D') => 'Halal only if the condition in this clause is met',
  ('MUIS', 'D') => 'Marked syubhah (doubtful) by source or process',
  ('SMIIC24', 'D') => 'Listed as doubtful: proof of a halal source needed',
  ('SMIIC24', 'H') => 'Listed as non-halal',
  (_, 'A') => 'Considers it halal',
  (_, 'H') => 'Considers it haram',
  (_, 'D') => 'Says its source or process must be checked',
  _ => 'Halal, with a condition to check',
};

/// Records that stand for a job title on a label, not for an ingredient.
const _classLabels = {
  'Emulsifier', 'Unnamed additive', 'Colouring', 'Seasoning', 'Vitamins',
  'Baking powder', //
};

/// Finished foods whose own ingredient list replaces them.
const _compounds = {
  'Chocolate', 'Margarine', 'Shortening', 'Soy sauce', 'Marshmallow',
  'Ice cream', 'Mayonnaise', 'Bread and baked goods', 'Worcestershire sauce',
  'Oyster sauce', 'Whipped topping and creamer', 'Caramel', 'Surimi',
  'Vegetable oil', 'Flavouring', 'Starter cultures', 'Spices', //
};

const _refines = {
  'Soy lecithin': 'Lecithin',
  'Sunflower lecithin': 'Lecithin',
  'Egg lecithin': 'Lecithin',
  'Vegetable mono- and diglycerides': 'Mono- and diglycerides',
  'Vegetable glycerin': 'Glycerol',
  'Vegetable stearic acid': 'Stearic acid',
  'Fish gelatin': 'Gelatin',
  'Pork gelatin': 'Gelatin',
  'Pork collagen': 'Collagen',
  'Porcine pepsin': 'Pepsin',
  'Porcine lipase': 'Lipase',
  'Porcine rennet': 'Rennet',
  'Bovine gelatin': 'Gelatin',
  'Microbial rennet': 'Rennet',
};

/// Says why an ingredient that an authority clears is still Mashbooh.
String _strictNote(List<Claim> claims) =>
    claims.any((c) => c.source == 'SMIIC24' && c.verdict == 'D')
    ? ' OIC/SMIIC 24 lists it as doubtful until its source is proven, so it '
          'is shown as Mashbooh.'
    : ' Because of this condition it is shown as Mashbooh.';

/// Ingredient name to reason, from data/concerns.psv.
Map<String, Concern> readConcerns(List<String> errors) {
  final out = <String, Concern>{};
  for (final line in File('data/concerns.psv').readAsLinesSync()) {
    if (line.trim().isEmpty || line.startsWith('#')) continue;
    final [code, risk, names] = line.split('|').map((x) => x.trim()).toList();
    final concern = Concern.parse(code);
    if (concern == null || concern.risk.name != risk) {
      errors.add('concerns: bad reason "$code | $risk"');
      continue;
    }
    for (final name in names.split(';').map((x) => x.trim())) {
      if (out.containsKey(name)) errors.add('concerns: $name is there twice');
      out[name] = concern;
    }
  }
  return out;
}

void main(List<String> args) {
  final strict = !args.contains('--balanced');
  final sources =
      (jsonDecode(File('data/sources.json').readAsStringSync())
              as Map<String, dynamic>)
          .cast<String, Map<String, dynamic>>();
  final errors = <String>[];
  final concerns = readConcerns(errors);

  final out = File('assets/ingredients.db');
  if (out.existsSync()) out.deleteSync();
  out.parent.createSync(recursive: true);
  final db = sqlite3.open(out.path)
    ..execute('''
      PRAGMA user_version = $schemaVersion;
      CREATE TABLE source(
        id TEXT PRIMARY KEY, title TEXT NOT NULL, organisation TEXT NOT NULL,
        url TEXT NOT NULL, published TEXT);
      CREATE TABLE ingredient(
        id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, e_number TEXT UNIQUE,
        status TEXT NOT NULL
          CHECK(status IN ('halal','haram','mashbooh','unknown')),
        explanation TEXT NOT NULL, category TEXT NOT NULL,
        verified_on TEXT NOT NULL, compound INTEGER NOT NULL DEFAULT 0,
        refines_id INTEGER REFERENCES ingredient(id),
        concern TEXT, CHECK((status = 'mashbooh') = (concern IS NOT NULL)));
      CREATE TABLE alias(
        alias TEXT PRIMARY KEY,
        ingredient_id INTEGER NOT NULL REFERENCES ingredient(id)) WITHOUT ROWID;
      CREATE TABLE evidence(
        ingredient_id INTEGER NOT NULL REFERENCES ingredient(id),
        source_id TEXT NOT NULL REFERENCES source(id),
        locator TEXT, position TEXT NOT NULL);
      CREATE INDEX evidence_ingredient ON evidence(ingredient_id);
      CREATE TABLE decree_substance(
        cas TEXT PRIMARY KEY, locator TEXT NOT NULL) WITHOUT ROWID;
      CREATE TABLE urdu(
        spoken TEXT PRIMARY KEY, english TEXT NOT NULL) WITHOUT ROWID;
      CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
      BEGIN;
    ''');

  sources.forEach((id, s) {
    db.execute('INSERT INTO source VALUES(?,?,?,?,?)', [
      id,
      s['title'],
      s['org'],
      s['url'],
      s['published'],
    ]);
  });

  final ids = <String, int>{};
  final aliases = <String, String>{};
  final counts = <HalalStatus, int>{};
  final risks = <Risk, int>{};
  final differs = <String>[];
  var category = '';
  var fallback = '';

  final lines = File('data/ingredients.psv').readAsLinesSync();
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    if (line.startsWith('@')) {
      final head = line.substring(1).split('|');
      category = head[0].trim();
      fallback = head[1].trim();
      continue;
    }
    // "Name || aliases" is short for an empty E-number column.
    final f = line.split('|').map((x) => x.trim()).toList();
    while (f.length < 5) {
      f.add('');
    }
    final [name, eNumber, aliasText, evidenceText, override] = f.sublist(0, 5);

    final claims = <Claim>[];
    for (final token in evidenceText.split(',').map((t) => t.trim())) {
      if (token.isEmpty || token == '-') continue;
      final m = RegExp(r'^(\w+)(?::([\w.]+))?=([AHDC])$').firstMatch(token);
      if (m == null || !sources.containsKey(m[1])) {
        errors.add('line ${i + 1}: bad evidence "$token"');
        continue;
      }
      if (m[1] == 'MS1500' && !_ms1500Clauses.containsKey(m[2])) {
        errors.add('line ${i + 1}: unknown MS 1500 clause "${m[2]}"');
        continue;
      }
      claims.add(Claim(m[1]!, m[2] ?? '', m[3]!));
    }

    final status = decide(claims, strict: strict);
    final contested = status != decide(claims, strict: !strict);
    if (contested) differs.add(name);
    var concern = concerns.remove(name);
    if (contested && strict) {
      concern ??= claims.any((c) => c.verdict == 'C')
          ? Concern.condition
          : Concern.listed;
    }
    if ((status == HalalStatus.mashbooh) != (concern != null)) {
      errors.add('concerns: $name is ${status.name}, reason: ${concern?.name}');
      continue;
    }
    if (concern != null) {
      risks[concern.risk] = (risks[concern.risk] ?? 0) + 1;
    }
    final explanation =
        (override.isEmpty ? fallback : override) +
        (strict && contested ? _strictNote(claims) : '');
    counts[status] = (counts[status] ?? 0) + 1;
    final id = ids.length + 1;
    ids[name] = id;
    final compound = _classLabels.contains(name)
        ? CompoundKind.classLabel
        : _compounds.contains(name)
        ? CompoundKind.compound
        : CompoundKind.none;
    db.execute('INSERT INTO ingredient VALUES(?,?,?,?,?,?,?,?,?,?)', [
      id, name, eNumber.isEmpty ? null : eNumber, status.name,
      explanation, category, verifiedOn,
      compound.index,
      _refines[name] == null ? null : ids[_refines[name]],
      concern?.name, //
    ]);
    for (final raw in [name, eNumber, ...aliasText.split(';')]) {
      final alias = Normalizer.normalize(raw);
      if (alias.isEmpty) continue;
      final owner = aliases[alias];
      if (owner == name) continue;
      if (owner != null) {
        errors.add('line ${i + 1}: "$raw" of $name already names $owner');
        continue;
      }
      aliases[alias] = name;
      db.execute('INSERT INTO alias VALUES(?,?)', [alias, id]);
    }
    for (final c in claims) {
      db.execute('INSERT INTO evidence VALUES(?,?,?,?)', [
        id,
        c.source,
        locate(c),
        describe(c),
      ]);
    }
  }
  errors.addAll(concerns.keys.map((n) => 'concerns: $n is not listed'));
  // Links may point forward in the file.
  _refines.forEach((a, b) {
    if (ids[a] == null || ids[b] == null) {
      errors.add('refines: $a or $b missing');
      return;
    }
    db.execute('UPDATE ingredient SET refines_id=? WHERE id=?', [
      ids[b],
      ids[a],
    ]);
  });
  for (final n in {..._classLabels, ..._compounds}) {
    if (!ids.containsKey(n)) errors.add('compound list: $n missing');
  }

  final urdu = <String, String>{};
  for (final line in File('data/urdu.psv').readAsLinesSync()) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final [english, spoken] = line.split('|').map((x) => x.trim()).toList();
    if (!aliases.containsKey(Normalizer.normalize(english))) {
      errors.add('urdu: $english is not listed');
    }
    for (final name in spoken.split(';')) {
      final key = SpokenNames.normalizeUrdu(name);
      if (urdu.containsKey(key)) {
        errors.add('urdu: $name of $english already names ${urdu[key]}');
        continue;
      }
      urdu[key] = english;
      db.execute('INSERT INTO urdu VALUES(?,?)', [key, english]);
    }
  }

  final cas = File('data/bpjph_301_2026_cas_index.tsv').readAsLinesSync();
  for (final row in cas.skip(1)) {
    final [number, list, entry] = row.split('\t');
    db.execute('INSERT INTO decree_substance VALUES(?,?)', [
      number,
      'list $list, entry $entry',
    ]);
  }
  db
    ..execute('INSERT INTO meta VALUES(?,?)', ['verified_on', verifiedOn])
    ..execute('INSERT INTO meta VALUES(?,?)', [
      'policy',
      strict ? 'strict' : 'balanced',
    ])
    ..execute('COMMIT')
    ..execute('VACUUM')
    ..close();

  if (errors.isNotEmpty) {
    out.deleteSync();
    stderr.writeln(errors.join('\n'));
    exit(1);
  }
  stdout
    ..writeln(
      '${ids.length} ingredients, ${aliases.length} names, '
      '${urdu.length} Urdu names, '
      '${cas.length - 1} decree substances, ${out.lengthSync() ~/ 1024} KB',
    )
    ..writeln(counts.entries.map((e) => '${e.key.name}: ${e.value}').join(', '))
    ..writeln(
      'Risk: ${risks.entries.map((e) => '${e.key.name} ${e.value}').join(', ')}',
    )
    ..writeln('Changes under the other policy: ${differs.length}')
    ..writeln(differs.join(', '));
}
