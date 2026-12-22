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
      language: ValueNotifier(null),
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
    expect(find.text('1 Haram · 2 Halal'), findsOneWidget);
  });

  testWidgets('an ingredient opens to its reasons and sources', (tester) async {
    await enter(tester, 'gelatin');
    await check(tester);
    await tester.tap(find.text('gelatin'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sources checked 20'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsWidgets);
  });

  testWidgets('shows the risk, what to check and a question', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    await enter(tester, 'sugar, gelatin, water');
    await check(tester);
    expect(find.text('Mashbooh, high risk'), findsNWidgets(2));
    expect(find.text('Mashbooh, low risk'), findsOneWidget);
    expect(
      find.text('1 Halal · Mashbooh: 1 high risk, 1 low risk'),
      findsOneWidget,
    );

    await tester.tap(find.text('gelatin'));
    await tester.pumpAndSettle();
    expect(find.text('What to check'), findsOneWidget);
    await tester.ensureVisible(find.text('Copy question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy question'));
    await tester.pumpAndSettle();
    expect(copied.single, startsWith('Which animal is the gelatin made from'));

    await tester.scrollUntilVisible(
      find.text('Copy questions for the manufacturer'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy questions for the manufacturer'));
    expect(copied.last, contains('1. Which animal is the gelatin'));
    expect(copied.last, contains('2. Is anything from animals'));
  });

  testWidgets('low risk with an unknown ingredient is not rated', (
    tester,
  ) async {
    await enter(tester, 'sugar, glorbium');
    await check(tester);
    expect(find.text('Mashbooh'), findsOneWidget);
    expect(find.textContaining('the risk cannot be rated'), findsOneWidget);
  });

  testWidgets('browse: search, filter and open', (tester) async {
    await start(tester);
    await tester.tap(find.text('Browse ingredients'));
    await tester.pumpAndSettle();
    expect(find.text('Not listed here does not mean halal.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'e441');
    await tester.pumpAndSettle();
    expect(find.text('1 ingredient'), findsOneWidget);
    await tester.tap(find.text('Gelatin, E441'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Avoid it unless'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'pork');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Halal'));
    await tester.pumpAndSettle();
    expect(find.text('0 ingredients'), findsOneWidget);
  });

  testWidgets('Urdu: right to left, and the choice is kept', (tester) async {
    await start(tester);
    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();
    expect(services.language.value, 'ur');
    final title = find.text('حلال اجزاء چیکر');
    expect(title, findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.rtl);

    await tester.tap(find.text('خود لکھیں'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gelatin, water, glorbium');
    await tester.tap(find.text('آگے بڑھیں'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اجزاء جانچیں'));
    await tester.pumpAndSettle();
    expect(find.text('مشتبہ، زیادہ خطرہ'), findsNWidgets(2));
    await tester.tap(find.text('gelatin'));
    await tester.pumpAndSettle();
    expect(find.textContaining('سور سے بنتا ہے'), findsOneWidget);
    expect(find.textContaining('Avoid it unless'), findsOneWidget);
    expect(find.text('انگریزی میں کاپی کریں'), findsOneWidget);
  });

  testWidgets('follows a phone set to Urdu', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ur', 'PK')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await start(tester);
    expect(find.text('اجزاء اسکین کریں'), findsOneWidget);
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
    await tester.scrollUntilVisible(
      find.text('gelatin'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('gelatin'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Browse ingredients'));
    await tester.tap(find.text('Browse ingredients'));
    await tester.pumpAndSettle();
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
