import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../l10n/strings.dart';
import 'ingredient_card.dart';
import 'services.dart';

/// Search and filter every ingredient in the database.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, required this.services});

  final Services services;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  static const _filters = <(HalalStatus?, Risk?)>[
    (null, null),
    (HalalStatus.halal, null),
    (HalalStatus.haram, null),
    (HalalStatus.mashbooh, Risk.high),
    (HalalStatus.mashbooh, Risk.low),
    (HalalStatus.unknown, null),
  ];

  String _query = '';
  (HalalStatus?, Risk?) _filter = _filters.first;

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final text = Theme.of(context).textTheme;
    final (status, risk) = _filter;
    final records = widget.services.catalog.browse(
      query: _query,
      status: status,
      risk: risk,
    );
    return Scaffold(
      appBar: AppBar(title: Text(strings.browse)),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  TextField(
                    onChanged: (value) => setState(() => _query = value),
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: strings.searchHint,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final filter in _filters)
                        ChoiceChip(
                          label: Text(
                            filter.$1 == null
                                ? strings.all
                                : strings.statusWithRisk(filter.$1!, filter.$2),
                          ),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.browseNote,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(strings.found(records.length), style: text.bodySmall),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverList.builder(
                itemCount: records.length,
                itemBuilder: (context, i) {
                  final record = records[i];
                  return IngredientCard(
                    key: ValueKey(record.id),
                    item: IngredientResult(
                      input: [record.name, ?record.eNumber].join(', '),
                      kind: MatchKind.exact,
                      record: record,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
