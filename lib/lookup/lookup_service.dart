import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/normalizer.dart';
import '../data/ingredient_repository.dart';

enum LookupOutcome {
  /// Both sources agree on what it is and the ruling is known. Saved.
  verified,

  /// The substance is identified, but no authority here rules on it.
  noRuling,

  /// The sources disagree, or only one of them knows the name.
  unverified,

  /// Neither source knows the name.
  notFound,

  /// No network, a timeout or a server problem.
  unavailable,
}

class Article {
  const Article(this.title, this.url);
  final String title;
  final String url;
}

class LookupResult {
  const LookupResult(
    this.input,
    this.outcome,
    this.message, {
    this.record,
    this.articles = const [],
  });

  final String input;
  final LookupOutcome outcome;
  final String message;
  final IngredientRecord? record;

  /// Articles by LPPOM's halal auditors that mention the ingredient. These are
  /// for reading. They never change a status.
  final List<Article> articles;
}

/// Looks up an unlisted name in free public sources.
///
/// No halal authority offers a public ruling API, so this service never reads
/// a ruling from a web page. It finds out what a name means and then applies
/// rulings the app already holds:
///
/// 1. Wikidata gives the E-number and CAS number for the name.
/// 2. PubChem must independently give the same CAS or compound number.
/// 3. The E-number leads to a record in the local database, or the CAS number
///    leads to an entry in Indonesia's exempt list.
///
/// Anything less leaves the ingredient Unknown.
class LookupService {
  LookupService(this._client, this._repository, {this.retryDelay = _delay});

  final http.Client _client;
  final IngredientRepository _repository;
  final Duration retryDelay;

  static const _delay = Duration(seconds: 2);
  static const _timeout = Duration(seconds: 12);
  static const _headers = {
    'User-Agent': 'HalalIngredientChecker/1.0 (mobile app)',
    'Accept': 'application/json',
  };

  Future<LookupResult> lookup(String input, IngredientCatalog catalog) async {
    final name = input.trim();
    try {
      final identities = await _wikidata(name);
      final articles = await _articles(name);
      if (identities.isEmpty) {
        return LookupResult(
          input,
          LookupOutcome.notFound,
          'No source identifies this name. It stays Unknown.',
          articles: articles,
        );
      }
      if (identities.length > 1) {
        return LookupResult(
          input,
          LookupOutcome.unverified,
          'This name can mean more than one substance. It stays Unknown.',
          articles: articles,
        );
      }
      final identity = identities.single;
      if (!await _confirmedByPubChem(name, identity)) {
        return LookupResult(
          input,
          LookupOutcome.unverified,
          'Wikidata lists it as "${identity.label}", but PubChem does not '
          'confirm this. It stays Unknown.',
          articles: articles,
        );
      }
      return await _rule(input, identity, catalog, articles);
    } on _Unavailable catch (e) {
      return LookupResult(input, LookupOutcome.unavailable, e.message);
    }
  }

  Future<LookupResult> _rule(
    String input,
    _Identity identity,
    IngredientCatalog catalog,
    List<Article> articles,
  ) async {
    final records = <int, IngredientRecord>{};
    for (final eNumber in identity.eNumbers) {
      final record = catalog.byENumber(eNumber);
      if (record != null) records[record.id] = record;
    }
    IngredientRecord? match;
    String? locator;
    if (records.length == 1) {
      match = records.values.single;
    } else if (records.isEmpty && identity.eNumbers.isEmpty) {
      for (final cas in identity.casNumbers) {
        locator ??= await _repository.decreeLocator(cas);
      }
    }
    final known = match != null && match.status != HalalStatus.unknown;
    if (!known && locator == null) {
      return LookupResult(
        input,
        LookupOutcome.noRuling,
        'Identified as ${identity.label}, but none of the halal authorities '
        'used by this app rules on it. It stays Unknown.',
        articles: articles,
      );
    }
    final record = await _repository.saveFinding(
      catalog: catalog,
      input: input,
      name: identity.label,
      identityUrl: identity.url,
      match: known ? match : null,
      decreeLocator: known ? null : locator,
    );
    return LookupResult(
      input,
      LookupOutcome.verified,
      'Identified as ${identity.label} and saved for offline use.',
      record: record,
      articles: articles,
    );
  }

  /// Substances whose English label or alias is exactly [name].
  Future<List<_Identity>> _wikidata(String name) async {
    final search = await _getJson(
      Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'wbsearchentities',
        'search': name,
        'language': 'en',
        'type': 'item',
        'limit': '7',
        'format': 'json',
      }),
    );
    final ids = [
      for (final hit in _list(search?['search']))
        if (hit case {'id': final String id}) id,
    ];
    if (ids.isEmpty) return const [];

    final details = await _getJson(
      Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'wbgetentities',
        'ids': ids.join('|'),
        'props': 'labels|aliases|claims',
        'languages': 'en',
        'format': 'json',
      }),
    );
    final wanted = Normalizer.normalize(name);
    final entities = details?['entities'];
    if (entities is! Map) return const [];
    final found = <_Identity>[];
    for (final id in ids) {
      final entity = entities[id];
      if (entity is! Map) continue;
      final label = switch (entity['labels']) {
        {'en': {'value': final String v}} => v,
        _ => null,
      };
      if (label == null) continue;
      final aliases = switch (entity['aliases']) {
        {'en': final List<dynamic> a} => a,
        _ => const <dynamic>[],
      };
      final names = [
        label,
        for (final a in aliases)
          if (a case {'value': final String v}) v,
      ];
      if (!names.any((n) => Normalizer.normalize(n) == wanted)) continue;
      final identity = _Identity(
        label: label,
        url: 'https://www.wikidata.org/wiki/$id',
        eNumbers: _claims(entity, 'P628').map(_toENumber).toSet(),
        casNumbers: _claims(entity, 'P231').toSet(),
        pubChemIds: _claims(entity, 'P662').toSet(),
      );
      if (identity.eNumbers.isNotEmpty || identity.casNumbers.isNotEmpty) {
        found.add(identity);
      }
    }
    return found;
  }

  static String _toENumber(String v) {
    final t = v.toLowerCase().replaceAll(' ', '');
    return t.startsWith('e') ? t : 'e$t';
  }

  static Iterable<String> _claims(Map<dynamic, dynamic> entity, String id) {
    final claims = entity['claims'];
    if (claims is! Map) return const [];
    return [
      for (final c in _list(claims[id]))
        if (c case {'mainsnak': {'datavalue': {'value': final String v}}})
          if (c['rank'] != 'deprecated') v,
    ];
  }

  Future<bool> _confirmedByPubChem(String name, _Identity identity) async {
    final json = await _getJson(
      Uri(
        scheme: 'https',
        host: 'pubchem.ncbi.nlm.nih.gov',
        pathSegments: [
          'rest', 'pug', 'compound', 'name', name, 'synonyms', 'JSON', //
        ],
      ),
    );
    final info = json?['InformationList'];
    if (info is! Map) return false;
    for (final item in _list(info['Information'])) {
      if (item is! Map) continue;
      if (identity.pubChemIds.contains('${item['CID']}')) return true;
      if (_list(item['Synonym']).any(identity.casNumbers.contains)) return true;
    }
    return false;
  }

  /// Extra reading. A failure here must not spoil the lookup itself.
  Future<List<Article>> _articles(String name) async {
    try {
      final json = await _get(
        Uri.https('halalmui.org', '/wp-json/wp/v2/search', {
          'search': name,
          'per_page': '3',
          'type': 'post',
          'subtype': 'post',
        }),
      );
      return [
        for (final a in _list(json))
          if (a case {'title': final String title, 'url': final String url})
            if (Uri.tryParse(url) case Uri(
              scheme: 'https',
              host: 'halalmui.org',
            ))
              Article(_unescape(title), url),
      ];
    } on _Unavailable {
      return const [];
    }
  }

  static String _unescape(String s) => s
      .replaceAllMapped(
        RegExp(r'&#0*(\d{1,6});'),
        (m) => String.fromCharCode(int.parse(m[1]!)),
      )
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&nbsp;', ' ')
      .trim();

  static List<dynamic> _list(Object? v) => v is List ? v : const [];

  Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    final json = await _get(uri);
    return json is Map<String, dynamic> ? json : null;
  }

  /// Null means "not found". Retries once when a server says it is busy.
  Future<Object?> _get(Uri uri) async {
    for (var attempt = 0; ; attempt++) {
      final http.Response response;
      try {
        response = await _client.get(uri, headers: _headers).timeout(_timeout);
      } on TimeoutException {
        throw const _Unavailable('The lookup took too long. Try again later.');
      } on SocketException {
        throw const _Unavailable('No internet connection.');
      } on http.ClientException {
        throw const _Unavailable('No internet connection.');
      }
      if (response.statusCode == 404) return null;
      if (response.statusCode == 200) {
        try {
          return jsonDecode(utf8.decode(response.bodyBytes));
        } on FormatException {
          throw const _Unavailable('A source sent an unreadable answer.');
        }
      }
      final busy = response.statusCode == 429 || response.statusCode == 503;
      if (!busy || attempt > 0) {
        throw const _Unavailable('A source is busy. Try again later.');
      }
      await Future<void>.delayed(retryDelay);
    }
  }
}

class _Identity {
  const _Identity({
    required this.label,
    required this.url,
    required this.eNumbers,
    required this.casNumbers,
    required this.pubChemIds,
  });

  final String label;
  final String url;
  final Set<String> eNumbers;
  final Set<String> casNumbers;
  final Set<String> pubChemIds;
}

class _Unavailable implements Exception {
  const _Unavailable(this.message);
  final String message;
}
