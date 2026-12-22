import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/lookup/lookup_service.dart';
import 'package:halal_ingredient_checker/ocr/ocr_service.dart';
import 'package:halal_ingredient_checker/ui/app.dart';
import 'package:halal_ingredient_checker/ui/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

void main() {
  late Services services;
  late List<Uri> requests;

  setUp(() async {
    requests = [];
    final repository = await openTestRepository();
    services = Services(
      catalog: await repository.loadCatalog(),
      lookup: LookupService(
        MockClient((request) async {
          requests.add(request.url);
          throw http.ClientException('offline');
        }),
        repository,
      ),
      ocr: const OcrService(),
    );
  });

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(HalalCheckerApp(load: () async => services));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String text) async {
    await start(tester);
    await tester.tap(find.text('Enter manually'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
  }

  Future<void> check(WidgetTester tester) async {
    await tester.tap(find.text('Check ingredients'));
    await tester.pumpAndSettle();
  }

  testWidgets('enter, review, correct and see results', (tester) async {
    await enter(tester, 'water, salt, gelatn. May contain nuts');
    expect(find.text('Review ingredients'), findsOneWidget);
    expect(find.textContaining('May contain nuts'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'gelatn'), 'rice');
    await check(tester);
    expect(find.textContaining('Every ingredient'), findsOneWidget);
    expect(find.textContaining('not a halal certificate'), findsOneWidget);
    expect(find.text('3 Halal'), findsOneWidget);
  });

  testWidgets('a removed row is not checked', (tester) async {
    await enter(tester, 'water, lard');
    await tester.tap(find.byTooltip('Remove').last);
    await tester.pumpAndSettle();
    await check(tester);
    expect(find.text('1 Halal'), findsOneWidget);
  });

  testWidgets('an added row is checked, and may hold a list', (tester) async {
    await enter(tester, 'water');
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'lard, salt');
    await check(tester);
    expect(find.text('2 Halal, 1 Haram'), findsOneWidget);
  });

  testWidgets('an ingredient opens to its reasons and sources', (tester) async {
    await enter(tester, 'gelatin');
    await check(tester);
    await tester.tap(find.text('gelatin'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sources checked 20'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsWidgets);
  });

  testWidgets('empty input asks for an ingredient', (tester) async {
    await enter(tester, '  ');
    expect(find.text('Enter at least one ingredient.'), findsOneWidget);
  });

  testWidgets('nothing is sent without consent', (tester) async {
    await enter(tester, 'glorbium, water');
    await check(tester);
    expect(requests, isEmpty);
    await tester.tap(find.text('Look up 1 unlisted name online'));
    await tester.pumpAndSettle();
    expect(find.textContaining('glorbium\n'), findsOneWidget);
    await tester.tap(find.text('Stay offline'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.text('Unknown'), findsWidgets);
  });

  testWidgets('a failed lookup says so and stays unknown', (tester) async {
    await enter(tester, 'glorbium');
    await check(tester);
    await tester.tap(find.text('Look up 1 unlisted name online'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();
    expect(requests, isNotEmpty);
    expect(find.text('No internet connection.'), findsOneWidget);
    expect(find.text('1 Unknown'), findsOneWidget);
    expect(find.text('Look up 1 unlisted name online'), findsOneWidget);
  });

  testWidgets('follows the dark setting of the phone', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await start(tester);
    final context = tester.element(find.text('Scan ingredients'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    await tester.ensureVisible(find.text('Enter manually'));
    await tester.tap(find.text('Enter manually'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gelatin, glorbium');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await check(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a database that will not open can be retried', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      HalalCheckerApp(
        load: () async => ++attempts == 1 ? throw StateError('x') : services,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Scan ingredients'), findsOneWidget);
  });

  group('photos', () {
    const channel = MethodChannel('halal_ingredient_checker/ocr');
    late File photo;

    setUp(() {
      photo = File('${Directory.systemTemp.createTempSync().path}/p.jpg')
        ..writeAsStringSync('x');
    });

    void answer(Future<Object?> Function(MethodCall call)? handler) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, handler);
    tearDown(() => answer(null));

    test('are deleted after reading', () async {
      answer((call) async => 'sugar');
      expect(await const OcrService().readAndDelete(photo.path), 'sugar');
      expect(photo.existsSync(), isFalse);
    });

    test('are deleted after a failure', () async {
      answer((call) async => throw PlatformException(code: 'ocr_failed'));
      await expectLater(
        const OcrService().readAndDelete(photo.path),
        throwsA(isA<OcrException>()),
      );
      expect(photo.existsSync(), isFalse);
    });
  });
}
