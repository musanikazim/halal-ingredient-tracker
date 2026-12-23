import 'dart:math' show Point;

import 'package:halal_ingredient_checker/core/layout.dart';
import 'dart:io';

import 'package:halal_ingredient_checker/core/catalog.dart';
import 'package:halal_ingredient_checker/data/ingredient_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens the real bundled database, with an empty in-memory learned store.
Future<IngredientRepository> openTestRepository() async {
  sqfliteFfiInit();
  final builtIn = await databaseFactoryFfi.openDatabase(
    '${Directory.current.path}/assets/ingredients.db',
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
  final learned = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: IngredientRepository.learnedVersion,
      onCreate: IngredientRepository.createLearnedSchema,
      singleInstance: false,
    ),
  );
  return IngredientRepository(builtIn, learned);
}

Future<IngredientCatalog> loadTestCatalog() async =>
    (await openTestRepository()).loadCatalog();

/// A printed line in a photo, with its top left corner at ([x], [y]).
TextLine line(
  String text,
  double x,
  double y, {
  double height = 30,
  double? width,
}) {
  final w = width ?? text.length * height * 0.5;
  return TextLine(text, [
    Point(x, y),
    Point(x + w, y),
    Point(x + w, y + height),
    Point(x, y + height),
  ]);
}
