import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'data/open_databases.dart';
import 'lookup/lookup_service.dart';
import 'ocr/ocr_service.dart';
import 'ui/app.dart';
import 'ui/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HalalCheckerApp(load: loadServices));
}

Future<Services> loadServices() async {
  final repository = await openRepository();
  final language = ValueNotifier(await repository.language());
  language.addListener(() {
    final code = language.value;
    if (code != null) unawaited(repository.saveLanguage(code));
  });
  return Services(
    catalog: await repository.loadCatalog(),
    lookup: LookupService(http.Client(), repository),
    ocr: const OcrService(),
    language: language,
  );
}
