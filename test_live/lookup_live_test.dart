import 'package:flutter_test/flutter_test.dart';
import 'package:halal_ingredient_checker/lookup/lookup_service.dart';
import 'package:http/http.dart' as http;

import '../test/support.dart';

/// Calls the real Wikidata, PubChem and LPPOM services. Kept out of the normal
/// tests because those services may be busy.
///
///   flutter test test_live
void main() {
  test('identifies real substances', () async {
    final repository = await openTestRepository();
    final catalog = await repository.loadCatalog();
    final service = LookupService(http.Client(), repository);
    final outcomes = <String, LookupOutcome>{};
    for (final name in ['tartrazine', 'silica gel', 'glorbium']) {
      final result = await service.lookup(name, catalog);
      outcomes[name] = result.outcome;
      // ignore: avoid_print
      print(
        '$name: ${result.outcome.name}. ${result.identity} '
        '[${result.record?.eNumber}, ${result.record?.status.name}] '
        '${result.articles.map((a) => a.url).toList()}',
      );
    }
    expect(outcomes['tartrazine'], LookupOutcome.verified);
    expect(outcomes['glorbium'], LookupOutcome.notFound);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
