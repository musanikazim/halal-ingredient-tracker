import '../core/catalog.dart';
import '../lookup/lookup_service.dart';
import '../ocr/ocr_service.dart';

/// What the screens need, passed from screen to screen.
class Services {
  const Services({
    required this.catalog,
    required this.lookup,
    required this.ocr,
  });

  final IngredientCatalog catalog;
  final LookupService lookup;
  final OcrService ocr;
}
