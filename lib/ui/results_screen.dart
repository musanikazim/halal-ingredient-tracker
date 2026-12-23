import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/normalizer.dart';
import '../l10n/strings.dart';
import '../lookup/lookup_service.dart';
import 'camera_screen.dart';
import 'ingredient_card.dart';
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
          // The sources are searched in English.
          Normalizer.normalize(item.input).isNotEmpty &&
          (_lookups[item.input]?.outcome.failed ?? true))
        item.input,
  ];

  Future<void> _lookUp() async {
    final names = _unlisted;
    const strings = Strings();
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.consentTitle),
        content: SingleChildScrollView(child: Text(strings.consent(names))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.stayOffline),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.agree),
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
        if (result.outcome.failed) {
          failure = strings.lookupMessage(result);
          break;
        }
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
    if (!mounted) return;
    showNote(context, failure ?? strings.verified(verified, names.length));
  }

  void _scanAgain() => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => CameraScreen(services: widget.services),
    ),
    (route) => route.isFirst,
  );

  @override
  Widget build(BuildContext context) {
    const strings = Strings();
    // Most serious first. Unknown comes before low risk, because an unknown
    // ingredient could be anything.
    int order(IngredientResult item) => switch (item.status) {
      HalalStatus.haram => 0,
      HalalStatus.mashbooh when item.risk == Risk.high => 1,
      HalalStatus.unknown => 2,
      HalalStatus.mashbooh => 3,
      HalalStatus.halal => 4,
    };
    final items = [
      for (var level = 0; level < 5; level++)
        ..._product.items.where((item) => order(item) == level),
    ];
    final doubtful = items.where((item) => item.risk != null).toList();
    final unlisted = _unlisted.length;
    return Scaffold(
      appBar: AppBar(title: Text(strings.resultsTitle)),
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
                      label: Text(strings.lookUp(unlisted)),
                    ),
                  const SizedBox(height: 12),
                  for (final item in items)
                    IngredientCard(
                      key: ValueKey(item.input),
                      item: item,
                      lookup: _lookups[item.input],
                    ),
                  if (doubtful.length > 1)
                    TextButton.icon(
                      onPressed: () =>
                          copyText(context, strings.message(doubtful)),
                      icon: const Icon(Icons.copy),
                      label: Text(strings.copyMessage),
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
                  label: Text(strings.scanAgain),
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
    const strings = Strings();
    final style = StatusStyle.of(context, product.status, product.risk);
    final text = Theme.of(context).textTheme;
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
                  strings.statusWithRisk(product.status, product.risk),
                  style: text.headlineMedium?.copyWith(
                    color: style.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(strings.summary(product), style: text.bodyLarge),
          const SizedBox(height: 8),
          Text(strings.counts(product), style: text.labelLarge),
          const SizedBox(height: 12),
          Text(strings.disclaimer, style: text.bodySmall),
        ],
      ),
    );
  }
}
