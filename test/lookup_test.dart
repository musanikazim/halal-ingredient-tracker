import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/core/catalog.dart';
import 'package:halal_ingredient_checker/core/models.dart';
import 'package:halal_ingredient_checker/data/ingredient_repository.dart';
import 'package:halal_ingredient_checker/lookup/lookup_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

/// Simulated answers in the format of the real services.
class FakeWeb {
  /// Wikidata items: id to label, aliases and claims.
  Map<String, Map<String, Object>> items = {};

  /// PubChem synonyms by compound id.
  Map<int, List<String>> compounds = {};
  int busyAnswers = 0;
  Object? wikidataError;
  int articleStatus = 200;
  final requests = <Uri>[];

  Future<http.Response> handle(http.Request request) async {
    final uri = request.url;
    requests.add(uri);
    if (busyAnswers > 0) {
      busyAnswers--;
      return http.Response('busy', 503);
    }
    switch (uri.host) {
      case 'www.wikidata.org':
        if (wikidataError != null) throw wikidataError!;
        if (uri.queryParameters['action'] == 'wbsearchentities') {
          return _json({
            'search': [
              for (final id in items.keys) {'id': id},
            ],
          });
        }
        return _json({
          'entities': {
            for (final MapEntry(:key, :value) in items.entries)
              key: {
                'labels': {
                  'en': {'value': value['label']},
                },
                'claims': {
                  for (final p in ['P628', 'P231', 'P662'])
                    if (value[p] != null)
                      p: [
                        {
                          'rank': 'normal',
                          'mainsnak': {
                            'datavalue': {'value': value[p]},
                          },
                        },
                      ],
                },
              },
          },
        });
      case 'pubchem.ncbi.nlm.nih.gov':
        if (compounds.isEmpty) return http.Response('{"Fault":{}}', 404);
        return _json({
          'InformationList': {
            'Information': [
              for (final MapEntry(:key, :value) in compounds.entries)
                {'CID': key, 'Synonym': value},
            ],
          },
        });
      case 'halalmui.org':
        if (articleStatus != 200) return http.Response('', articleStatus);
        return _json([
          {
            'title': 'Is it halal &amp; safe?',
            'url': 'https://halalmui.org/a/',
          },
          {'title': 'Elsewhere', 'url': 'https://example.com/'},
        ]);
    }
    fail('Unexpected host ${uri.host}');
  }

  static http.Response _json(Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
}

void main() {
  late FakeWeb web;
  late IngredientRepository repository;
  late IngredientCatalog catalog;
  late LookupService service;

  setUp(() async {
    web = FakeWeb();
    repository = await openTestRepository();
    catalog = await repository.loadCatalog();
    service = LookupService(
      MockClient(web.handle),
      repository,
      retryDelay: Duration.zero,
    );
  });

  // Invented names, so the bundled database cannot answer first.
  const name = 'zorbium gum';

  void known({String? eNumber, String? cas}) {
    web.items = {
      'Q1': {'label': name, 'P628': ?eNumber, 'P231': ?cas, 'P662': '77'},
    };
    web.compounds = {
      77: ['something', ?cas],
    };
  }

  test('an agreed E-number takes the listed ruling and is kept', () async {
    known(eNumber: 'E 471', cas: '1-1-1');
    final result = await service.lookup(name, catalog);
    expect(result.outcome, LookupOutcome.verified);
    expect(result.record!.status, HalalStatus.mashbooh);
    expect(catalog.classify(name).status, HalalStatus.mashbooh);

    final reloaded = await repository.loadCatalog();
    final record = reloaded.classify(name).record!;
    expect(record.learned, isTrue);
    expect(record.evidence.last.url, 'https://www.wikidata.org/wiki/Q1');
  });

  test('an agreed CAS number on the exempt list is halal', () async {
    final cas = (await _firstDecreeCas(repository))!;
    known(cas: cas);
    final result = await service.lookup(name, catalog);
    expect(result.outcome, LookupOutcome.verified);
    expect(result.record!.status, HalalStatus.halal);
    expect(result.record!.evidence.first.locator, contains('entry'));
  });

  test('an E-number outside the database blocks the exempt list', () async {
    known(eNumber: 'E9999', cas: await _firstDecreeCas(repository));
    final result = await service.lookup(name, catalog);
    expect(result.outcome, LookupOutcome.noRuling);
    expect(catalog.classify(name).status, HalalStatus.unknown);
  });

  Future<void> staysUnknown(LookupOutcome outcome) async {
    final result = await service.lookup(name, catalog);
    expect(result.outcome, outcome);
    expect(result.record, isNull);
    expect(catalog.classify(name).status, HalalStatus.unknown);
    final reloaded = await repository.loadCatalog();
    expect(reloaded.classify(name).status, HalalStatus.unknown);
  }

  test('disagreement between sources stays unknown', () async {
    known(eNumber: 'E500', cas: '1-1-1');
    web.compounds = {
      99: ['2-2-2'],
    };
    await staysUnknown(LookupOutcome.unverified);
  });

  test('a name PubChem does not know stays unknown', () async {
    known(eNumber: 'E500');
    web.compounds = {};
    await staysUnknown(LookupOutcome.unverified);
  });

  test('a name with two meanings stays unknown', () async {
    web.items = {
      'Q1': {'label': name, 'P628': 'E500'},
      'Q2': {'label': name, 'P628': 'E120'},
    };
    await staysUnknown(LookupOutcome.unverified);
  });

  test('a search hit with another name is not used', () async {
    web.items = {
      'Q1': {'label': 'zorbium gum factory', 'P628': 'E500'},
    };
    await staysUnknown(LookupOutcome.notFound);
  });

  test('a substance without a ruling stays unknown', () async {
    known(cas: '1-1-1');
    await staysUnknown(LookupOutcome.noRuling);
  });

  test('no connection stays unknown', () async {
    web.wikidataError = const SocketException('offline');
    await staysUnknown(LookupOutcome.unavailable);
  });

  test('retries a busy server once, then gives up', () async {
    known(eNumber: 'E471');
    web.busyAnswers = 1;
    expect(
      (await service.lookup(name, catalog)).outcome,
      LookupOutcome.verified,
    );
    web
      ..busyAnswers = 99
      ..requests.clear();
    final result = await service.lookup('another name', catalog);
    expect(result.outcome, LookupOutcome.unavailable);
    expect(web.requests, hasLength(2));
  });

  test('articles are links only, and may fail', () async {
    final found = await service.lookup(name, catalog);
    expect(found.outcome, LookupOutcome.notFound);
    expect(found.articles.single.title, 'Is it halal & safe?');
    web.articleStatus = 500;
    known(eNumber: 'E471');
    expect(
      (await service.lookup(name, catalog)).outcome,
      LookupOutcome.verified,
    );
  });

  test('sends the name to the three announced hosts only', () async {
    known(eNumber: 'E471');
    await service.lookup(name, catalog);
    expect(web.requests.map((u) => u.host).toSet(), {
      'www.wikidata.org',
      'pubchem.ncbi.nlm.nih.gov',
      'halalmui.org',
    });
    expect(web.requests.every((u) => u.scheme == 'https'), isTrue);
  });
}

/// The first CAS number on the exempt list.
Future<String?> _firstDecreeCas(IngredientRepository repository) async {
  final lines = File('data/bpjph_301_2026_cas_index.tsv').readAsLinesSync();
  final cas = lines[1].split('\t').first;
  return await repository.decreeLocator(cas) == null ? null : cas;
}
