import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'ingredient_repository.dart';

/// Raise this whenever assets/ingredients.db changes, so that installed apps
/// replace their copy.
const bundledDataVersion = 4;

/// Copies the bundled database out of the app package when needed and opens
/// both databases.
Future<IngredientRepository> openRepository() async {
  final dir = await getDatabasesPath();
  await Directory(dir).create(recursive: true);
  final file = File(p.join(dir, 'ingredients_v$bundledDataVersion.db'));
  if (!file.existsSync()) await _install(file);

  Database builtIn;
  try {
    builtIn = await openReadOnlyDatabase(file.path);
    await builtIn.rawQuery('SELECT 1 FROM ingredient LIMIT 1');
  } on DatabaseException {
    // A copy cut short by a crash or a full disk is replaced once.
    await _install(file);
    builtIn = await openReadOnlyDatabase(file.path);
  }
  final learned = await openDatabase(
    p.join(dir, 'learned.db'),
    version: IngredientRepository.learnedVersion,
    onCreate: IngredientRepository.createLearnedSchema,
    onUpgrade: IngredientRepository.upgradeLearnedSchema,
  );
  return IngredientRepository(builtIn, learned);
}

Future<void> _install(File target) async {
  final data = await rootBundle.load('assets/ingredients.db');
  final temp = File('${target.path}.tmp');
  await temp.writeAsBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    flush: true,
  );
  await temp.rename(target.path);
  for (final f in target.parent.listSync().whereType<File>()) {
    final name = p.basename(f.path);
    if (name.startsWith('ingredients_v') && name != p.basename(target.path)) {
      f.deleteSync();
    }
  }
}
