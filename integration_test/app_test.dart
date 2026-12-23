import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/layout.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/core/parser.dart';
import 'package:halal_ingredient_checker/main.dart';
import 'package:halal_ingredient_checker/ui/app.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Runs on a device or emulator with the real database and the real OCR
/// engine:
///
///   flutter test integration_test
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reads a printed label on the device', (tester) async {
    final services = await loadServices();
    final photo = await _drawLabel(
      'INGREDIENTS: Wheat flour, sugar, palm oil, '
      'whey powder, pork gelatine, emulsifier (E471), citric acid, salt, '
      'natural flavouring.\n\nMay contain traces of nuts.',
    );
    final (readings, _) = await services.ocr.readAndDelete(photo.path);
    final (_, area) = LabelLayout(services.catalog).best(readings);
    debugPrint('OCR: ${area.text}');
    expect(area.kind, AreaKind.heading);
    expect(photo.existsSync(), isFalse);

    final label = IngredientParser(
      services.catalog,
      scanned: true,
    ).parse(area.text);
    final product = services.catalog.assess(label.ingredients);
    final statuses = {
      for (final item in product.items)
        if (item.record != null) item.record!.name: item.status,
    };
    debugPrint('Assessed: $statuses');
    expect(statuses['Pork gelatin'], HalalStatus.haram);
    expect(statuses['Mono- and diglycerides'], HalalStatus.mashbooh);
    expect(statuses['Salt'], HalalStatus.halal);
    expect(statuses, hasLength(9));
    expect(product.status, HalalStatus.haram);
    expect(area.text, isNot(contains('May contain')));
    debugPrint('Label test passed');
  });

  testWidgets('an unreadable photo gives an error', (tester) async {
    final services = await loadServices();
    final file = File('${Directory.systemTemp.path}/broken.jpg')
      ..writeAsStringSync('not a photo');
    await expectLater(services.ocr.readAndDelete(file.path), throwsA(anything));
    expect(file.existsSync(), isFalse);
  });

  testWidgets('enter a list and see the result', (tester) async {
    await tester.pumpWidget(const HalalCheckerApp(load: loadServices));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enter manually'));
    await tester.pumpAndSettle();
    // enterText does nothing in a release build, so fill the field directly.
    final field = tester.widget<TextField>(find.byType(TextField));
    field.controller!.text = 'water, rice, salt';
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check ingredients'));
    await tester.pumpAndSettle();
    expect(find.text('3 Halal'), findsOneWidget);
  });
}

/// Draws a label as a picture file.
Future<File> _drawLabel(String text) async {
  const width = 1200.0;
  const height = 900.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFF4F1EA),
    );
  TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Color(0xFF222222), fontSize: 40),
      ),
      textDirection: TextDirection.ltr,
    )
    ..layout(maxWidth: width - 120)
    ..paint(canvas, const Offset(60, 60));
  final image = await recorder.endRecording().toImage(
    width.toInt(),
    height.toInt(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('${Directory.systemTemp.path}/label.png');
  return file.writeAsBytes(bytes!.buffer.asUint8List());
}
