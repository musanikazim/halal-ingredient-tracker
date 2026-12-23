import '../core/catalog.dart';
import '../core/spoken_names.dart';
import '../lookup/lookup_service.dart';
import '../ocr/ocr_service.dart';
import '../speech/speech_service.dart';

/// What the screens need, passed from screen to screen.
class Services {
  const Services({
    required this.catalog,
    required this.lookup,
    required this.ocr,
    required this.speech,
    required this.spokenNames,
  });

  final IngredientCatalog catalog;
  final LookupService lookup;
  final OcrService ocr;
  final SpeechService speech;
  final SpokenNames spokenNames;
}
