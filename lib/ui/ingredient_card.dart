import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../l10n/strings.dart';
import '../lookup/lookup_service.dart';
import 'theme.dart';

void showNote(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

void copyText(BuildContext context, String text) {
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  showNote(context, Strings.of(context).copied);
}

/// One ingredient. Opens to the reason, what to check, and the sources.
class IngredientCard extends StatelessWidget {
  const IngredientCard({super.key, required this.item, this.lookup});

  final IngredientResult item;
  final LookupResult? lookup;

  Future<void> _open(BuildContext context, String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      opened = false;
    }
    if (!opened && context.mounted) {
      showNote(context, Strings.of(context).noBrowser);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final style = StatusStyle.of(context, item.status, item.risk);
    final text = Theme.of(context).textTheme;
    final record = item.record;
    final risk = item.risk;
    final concern = risk == null ? null : record?.concern;
    final online = lookup;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        shape: const Border(),
        leading: Icon(style.icon, color: style.foreground),
        title: Text(item.input),
        subtitle: Text(
          strings.statusWithRisk(item.status, risk),
          style: TextStyle(
            color: style.foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Text(strings.explain(item)),
          if (risk != null) ...[
            const SizedBox(height: 8),
            Text(strings.riskMeaning(risk), style: text.bodySmall),
          ],
          if (concern != null) ...[
            const SizedBox(height: 16),
            Text(strings.whatToCheck, style: text.titleSmall),
            const SizedBox(height: 4),
            Text(strings.advice(concern)),
            const SizedBox(height: 8),
            _Question(concern: concern, name: item.input),
          ],
          if (strings.isUrdu && record != null) ...[
            const SizedBox(height: 16),
            Text(strings.englishDetail, style: text.titleSmall),
            const SizedBox(height: 4),
            Text(item.explanation, textDirection: TextDirection.ltr),
          ],
          if (record != null) ...[
            const SizedBox(height: 12),
            Text(
              strings.listedAs(
                [record.name, ?record.eNumber].join(', '),
                record.verifiedOn,
              ),
              style: text.bodySmall,
            ),
            for (final e in record.evidence)
              _Link(
                title: '${e.organisation}: ${e.title}',
                detail: [
                  e.position,
                  ?e.locator,
                  if (e.published != null) 'published ${e.published}',
                ].join(', '),
                onTap: () => _open(context, e.url),
              ),
          ],
          if (online != null) ...[
            const SizedBox(height: 8),
            Text(strings.onlineLookup(strings.lookupMessage(online))),
            if (online.articles.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(strings.articles, style: text.bodySmall),
            ],
            for (final a in online.articles)
              _Link(
                title: a.title,
                detail: 'halalmui.org',
                onTap: () => _open(context, a.url),
              ),
          ],
        ],
      ),
    );
  }
}

/// A ready question for the manufacturer. The Urdu interface also offers the
/// English one, because many manufacturers are abroad.
class _Question extends StatelessWidget {
  const _Question({required this.concern, required this.name});

  final Concern concern;
  final String name;

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final question = strings.question(concern, name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '“$question”',
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
        Wrap(
          children: [
            TextButton.icon(
              onPressed: () => copyText(context, question),
              icon: const Icon(Icons.copy, size: 18),
              label: Text(strings.copyQuestion),
            ),
            if (strings.isUrdu)
              TextButton.icon(
                onPressed: () => copyText(
                  context,
                  const Strings(false).question(concern, name),
                ),
                icon: const Icon(Icons.copy, size: 18),
                label: Text(strings.copyInEnglish),
              ),
          ],
        ),
      ],
    );
  }
}

/// Titles of sources are in English in either language.
class _Link extends StatelessWidget {
  const _Link({required this.title, required this.detail, required this.onTap});

  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: onTap,
    ),
  );
}
