import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../lookup/lookup_service.dart';
import 'camera_screen.dart';
import 'services.dart';
import 'theme.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    required this.services,
    required this.ingredients,
  });

  final Services services;
  final List<String> ingredients;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late ProductAssessment _product = _assess();
  final _lookups = <String, LookupResult>{};
  bool _searching = false;

  ProductAssessment _assess() =>
      widget.services.catalog.assess(widget.ingredients);

  /// Names the database does not have. A listed ingredient without a ruling
  /// is left out, because these sources were already searched for it.
  List<String> get _unlisted => [
    for (final item in _product.items)
      if (item.status == HalalStatus.unknown &&
          item.kind != MatchKind.exact &&
          (_lookups[item.input]?.outcome ?? LookupOutcome.unavailable) ==
              LookupOutcome.unavailable)
        item.input,
  ];

  Future<void> _lookUp() async {
    final names = _unlisted;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use the internet?'),
        content: SingleChildScrollView(
          child: Text(
            'These names will be sent to wikidata.org, '
            'pubchem.ncbi.nlm.nih.gov and halalmui.org:\n\n'
            '${names.join('\n')}\n\n'
            'Nothing else is sent. Like any website, they can see your '
            'internet address.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay offline'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Look up'),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;

    setState(() => _searching = true);
    var verified = 0;
    String? failure;
    try {
      for (final name in names) {
        final result = await widget.services.lookup.lookup(
          name,
          widget.services.catalog,
        );
        if (!mounted) return;
        setState(() {
          _lookups[name] = result;
          _product = _assess();
        });
        if (result.outcome == LookupOutcome.verified) verified++;
        if (result.outcome == LookupOutcome.unavailable) {
          failure = result.message;
          break;
        }
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
    _say(failure ?? 'Verified $verified of ${names.length}.');
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openLink(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      opened = false;
    }
    if (!opened) _say('No browser could open this link.');
  }

  void _scanAgain() => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => CameraScreen(services: widget.services),
    ),
    (route) => route.isFirst,
  );

  @override
  Widget build(BuildContext context) {
    const order = [
      HalalStatus.haram,
      HalalStatus.mashbooh,
      HalalStatus.unknown,
      HalalStatus.halal,
    ];
    final unlisted = _unlisted.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Results')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Summary(product: _product),
                  const SizedBox(height: 12),
                  if (_searching)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: LinearProgressIndicator(),
                    )
                  else if (unlisted > 0)
                    OutlinedButton.icon(
                      onPressed: _lookUp,
                      icon: const Icon(Icons.travel_explore),
                      label: Text(
                        unlisted == 1
                            ? 'Look up 1 unlisted name online'
                            : 'Look up $unlisted unlisted names online',
                      ),
                    ),
                  const SizedBox(height: 12),
                  for (final status in order)
                    for (final item in _product.items)
                      if (item.status == status)
                        _IngredientCard(
                          key: ValueKey(item.input),
                          item: item,
                          lookup: _lookups[item.input],
                          onOpenLink: _openLink,
                        ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _scanAgain,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Scan again'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.product});

  final ProductAssessment product;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(context, product.status);
    final text = Theme.of(context).textTheme;
    final counts = [
      for (final s in HalalStatus.values)
        if (product.count(s) > 0) '${product.count(s)} ${s.label}',
    ].join(', ');
    final meaning = switch (product.status) {
      HalalStatus.halal =>
        'Every ingredient on this list is assessed as halal.',
      HalalStatus.haram => 'At least one ingredient is haram.',
      HalalStatus.mashbooh =>
        'At least one ingredient depends on its source or process. Look for a '
            'halal certificate or ask the manufacturer.',
      HalalStatus.unknown =>
        'At least one ingredient has no reliable ruling here, so the product '
            'cannot be called halal.',
    };
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(style.icon, color: style.foreground, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  product.status.label,
                  style: text.headlineMedium?.copyWith(
                    color: style.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(meaning, style: text.bodyLarge),
          const SizedBox(height: 8),
          Text(counts, style: text.labelLarge),
          const SizedBox(height: 12),
          Text(
            'This is an ingredient check, not a halal certificate. It cannot '
            'see hidden processing aids or cross-contamination.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _IngredientCard extends StatelessWidget {
  const _IngredientCard({
    super.key,
    required this.item,
    required this.lookup,
    required this.onOpenLink,
  });

  final IngredientResult item;
  final LookupResult? lookup;
  final void Function(String url) onOpenLink;

  @override
  Widget build(BuildContext context) {
    final style = StatusStyle.of(context, item.status);
    final text = Theme.of(context).textTheme;
    final record = item.record;
    final listedAs = record == null
        ? null
        : [record.name, ?record.eNumber].join(', ');
    final reading = lookup;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ExpansionTile(
        shape: const Border(),
        leading: Icon(style.icon, color: style.foreground),
        title: Text(item.input),
        subtitle: Text(
          item.status.label,
          style: TextStyle(
            color: style.foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Text(item.explanation),
          if (listedAs != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                record!.verifiedOn.isEmpty
                    ? 'Listed as $listedAs'
                    : 'Listed as $listedAs. '
                          'Sources checked ${record.verifiedOn}.',
                style: text.bodySmall,
              ),
            ),
          if (record != null)
            for (final e in record.evidence)
              _Link(
                title: '${e.organisation}: ${e.title}',
                detail: [
                  e.position,
                  ?e.locator,
                  if (e.published != null) 'published ${e.published}',
                ].join('. '),
                onTap: () => onOpenLink(e.url),
              ),
          if (reading != null) ...[
            const SizedBox(height: 8),
            Text('Online lookup: ${reading.message}'),
            if (reading.articles.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Articles by LPPOM (Indonesia) for your own reading. They do '
                'not change the status.',
                style: text.bodySmall,
              ),
            ],
            for (final a in reading.articles)
              _Link(
                title: a.title,
                detail: 'halalmui.org',
                onTap: () => onOpenLink(a.url),
              ),
          ],
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.title, required this.detail, required this.onTap});

  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: onTap,
    );
  }
}
