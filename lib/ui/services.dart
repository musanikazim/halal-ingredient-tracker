import 'package:flutter/foundation.dart';

import '../core/catalog.dart';
import '../lookup/lookup_service.dart';
import '../ocr/ocr_service.dart';

/// What the screens need, passed from screen to screen.
class Services {
  const Services({
    required this.catalog,
    required this.lookup,
    required this.ocr,
    required this.language,
  });

  final IngredientCatalog catalog;
  final LookupService lookup;
  final OcrService ocr;

  /// The chosen language code, or null to follow the phone.
  final ValueNotifier<String?> language;
}
