import 'dart:async';
import 'dart:io';
import 'dart:math' show Point;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/layout.dart';
import 'package:halal_ingredient_checker/core/spoken_names.dart';
import 'package:halal_ingredient_checker/lookup/lookup_service.dart';
import 'package:halal_ingredient_checker/ocr/ocr_service.dart';
import 'package:halal_ingredient_checker/speech/speech_service.dart';
import 'package:halal_ingredient_checker/ui/app.dart';
import 'package:halal_ingredient_checker/ui/area_screen.dart';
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
    final catalog = await repository.loadCatalog();
    services = Services(
      catalog: catalog,
      lookup: LookupService(
        MockClient((request) async {
          requests.add(request.url);
          throw http.ClientException('offline');
        }),
        repository,
      ),
      ocr: const OcrService(),
      speech: const SpeechService(),
      spokenNames: SpokenNames(catalog, await repository.loadUrduNames()),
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

  group('voice', () {
    late List<MethodCall> calls;

    /// Answers like a phone with this [support] that hears [guesses].
    void phone(WidgetTester tester, String support, Object guesses) {
      calls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('halal_ingredient_checker/speech'),
        (call) async {
          calls.add(call);
          if (call.method == 'support') return support;
          if (call.method != 'listen') return null;
          if (guesses is PlatformException) throw guesses;
          return guesses;
        },
      );
    }

    Iterable<String> methods() => calls.map((c) => c.method);

    Future<void> speak(WidgetTester tester, {bool urdu = false}) async {
      await start(tester);
      await tester.tap(find.text('Say an ingredient'));
      await tester.pumpAndSettle();
      if (urdu) {
        await tester.tap(find.text('Urdu'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pumpAndSettle();
    }

    testWidgets('Urdu is shown with its English name, then checked', (
      tester,
    ) async {
      phone(tester, 'offline', ['چینی اور جیلاٹن']);
      await speak(tester, urdu: true);
      expect(calls.last.arguments, {'language': 'ur-PK', 'offline': true});
      expect(find.text('چینی = Sugar'), findsOneWidget);
      expect(find.text('جیلاٹن = Gelatin'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.textContaining('not sent anywhere'), findsOneWidget);
      expect(find.text('Results'), findsNothing);
      await check(tester);
      expect(find.text('Mashbooh: 1 high risk, 1 low risk'), findsOneWidget);
    });

    testWidgets('a new question after a check starts a new list', (
      tester,
    ) async {
      phone(tester, 'offline', ['lard']);
      await speak(tester);
      await check(tester);
      phone(tester, 'offline', ['salt']);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pumpAndSettle();
      expect(find.text('lard'), findsNothing);
      await check(tester);
      expect(find.text('1 Halal'), findsOneWidget);
    });

    testWidgets('no sound may leave the phone without consent', (tester) async {
      phone(tester, 'service', ['sugar']);
      await speak(tester);
      expect(find.textContaining('may send your voice'), findsOneWidget);
      expect(methods(), ['support']);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(methods(), ['support']);

      await tester.tap(find.byTooltip('Start listening'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use it'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments, {'language': 'en-US', 'offline': false});
      expect(find.text('sugar'), findsOneWidget);
      expect(find.textContaining('may use the internet'), findsOneWidget);

      // Urdu is asked about separately.
      await tester.tap(find.text('Urdu'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pumpAndSettle();
      expect(find.textContaining('may send your voice'), findsOneWidget);
    });

    testWidgets('an offline language file can be downloaded', (tester) async {
      phone(tester, 'download', ['چینی']);
      await speak(tester, urdu: true);
      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      expect(methods(), ['support', 'download']);
    });

    testWidgets('a phone without Urdu says so', (tester) async {
      phone(tester, 'none', const <String>[]);
      await speak(tester, urdu: true);
      expect(find.textContaining('cannot recognise spoken Urdu'), findsOne);
      expect(methods(), ['support']);
    });

    testWidgets('a refused microphone is explained', (tester) async {
      phone(tester, 'offline', PlatformException(code: 'denied'));
      await speak(tester);
      expect(find.textContaining('Microphone access is off'), findsOneWidget);
    });

    testWidgets('another guess replaces the first', (tester) async {
      phone(tester, 'offline', ['ham', 'yam', 'jam', 'lamb']);
      await speak(tester);
      expect(find.text('ham'), findsOneWidget);
      final other = find.widgetWithText(ActionChip, 'lamb');
      await tester.ensureVisible(other);
      await tester.pumpAndSettle();
      await tester.tap(other);
      await tester.pumpAndSettle();
      expect(find.text('ham'), findsNothing);
      expect(find.text('lamb'), findsOneWidget);
    });

    testWidgets('an unlisted Urdu word is Unknown, never dropped', (
      tester,
    ) async {
      phone(tester, 'offline', ['نمک اور کھٹمل']);
      await speak(tester, urdu: true);
      expect(find.textContaining('will show as Unknown'), findsOneWidget);
      await check(tester);
      expect(find.text('1 Unknown · 1 Halal'), findsOneWidget);
      expect(find.textContaining('Look up'), findsNothing);
    });

    testWidgets('leaving the screen stops the microphone', (tester) async {
      phone(tester, 'offline', const <String>[]);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('halal_ingredient_checker/speech'),
        (call) {
          calls.add(call);
          return switch (call.method) {
            'support' => Future.value('offline'),
            'listen' => Completer<Object?>().future,
            _ => Future.value(),
          };
        },
      );
      await start(tester);
      await tester.tap(find.text('Say an ingredient'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Start listening'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Listening'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(methods().last, 'cancel');
    });
  });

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

  testWidgets('stays in English on a phone set to Urdu', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ur', 'PK')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await enter(tester, 'gelatin');
    await check(tester);
    final title = find.text('Results');
    expect(Directionality.of(tester.element(title)), TextDirection.ltr);
  });

  testWidgets('names the word that made an ingredient haram', (tester) async {
    await enter(tester, 'smoky Bacon crunch, water');
    await check(tester);
    expect(find.text('Haram, because of "Bacon"'), findsOneWidget);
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
      answer(
        (call) async => [
          {
            'width': 100,
            'height': 200,
            'lines': [
              {
                'text': 'sugar',
                'corners': [1, 2, 30, 2, 30, 9, 1, 9],
              },
            ],
          },
        ],
      );
      final (readings, picture) = await const OcrService().readAndDelete(
        photo.path,
      );
      final text = readings.single;
      expect(text.lines.single.text, 'sugar');
      expect(text.lines.single.corners[2], const Point(30.0, 9.0));
      expect(picture, 'x'.codeUnits);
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

  group('choosing the area', () {
    Future<void> show(WidgetTester tester, List<TextLine> lines) async {
      final photo = PhotoText(width: 1000, height: 1500, lines: lines);
      await tester.pumpWidget(
        MaterialApp(
          home: AreaScreen(
            services: services,
            picture: Uint8List(0),
            photo: photo,
            area: LabelLayout(services.catalog).find(photo),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('reads the list that was found', (tester) async {
      await show(tester, [
        line('BEST SNACKS LTD', 100, 100),
        line('Ingredients: sugar, lodised salt,', 100, 200),
        line('gelatin.', 100, 250),
      ]);
      expect(find.textContaining('covers the whole'), findsOneWidget);
      await tester.tap(find.text('Read this area'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'gelatin'), findsOneWidget);
      expect(find.text('Read as "lodised salt"'), findsOneWidget);
      expect(find.textContaining('SNACKS'), findsNothing);
    });

    testWidgets('reads only what is inside after moving', (tester) async {
      await show(tester, [
        line('Ingredients: sugar, gelatin.', 100, 200),
        line('Salt', 100, 1200),
      ]);
      final picture = tester.getRect(find.byType(AspectRatio));
      final scale = picture.width / 1000;
      // Drag the middle of the box down to the second text.
      await tester.dragFrom(
        picture.topLeft + const Offset(300, 200) * scale,
        const Offset(0, 1000) * scale,
        touchSlopY: 0,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read this area'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Salt'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'gelatin'), findsNothing);
    });

    testWidgets('says so when it is a nutrition table', (tester) async {
      await show(tester, [
        line('Nutrition Facts', 100, 100),
        line('Total Fat 0g', 100, 200),
        line('Sodium 0mg', 100, 250),
        line('Sugars 60g', 100, 300),
        line('Protein 0g', 100, 350),
      ]);
      expect(find.textContaining('nutrition table'), findsOneWidget);
    });
  });
}
