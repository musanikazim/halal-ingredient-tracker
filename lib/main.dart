import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'core/spoken_names.dart';
import 'data/open_databases.dart';
import 'lookup/lookup_service.dart';
import 'ocr/ocr_service.dart';
import 'speech/speech_service.dart';
import 'ui/app.dart';
import 'ui/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HalalCheckerApp(load: loadServices));
}

Future<Services> loadServices() async {
  final repository = await openRepository();
  final catalog = await repository.loadCatalog();
  return Services(
    catalog: catalog,
    lookup: LookupService(http.Client(), repository),
    ocr: const OcrService(),
    speech: const SpeechService(),
    spokenNames: SpokenNames(catalog, await repository.loadUrduNames()),
  );
}
