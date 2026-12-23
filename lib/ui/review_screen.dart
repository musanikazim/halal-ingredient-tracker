import 'package:material_ui/material_ui.dart';

import '../core/parser.dart';
import '../l10n/strings.dart';
import 'manual_entry_screen.dart';
import 'results_screen.dart';
import 'services.dart';

/// The user corrects the ingredient list here before anything is checked.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.services,
    required this.label,
    required this.sourceText,
    this.scanned = false,
  });

  final Services services;
  final ParsedLabel label;

  /// The text the list was split from.
  final String sourceText;
  final bool scanned;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final List<TextEditingController> _rows = [
    for (final name in widget.label.ingredients)
      TextEditingController(text: name),
  ];
  late final _readAs = {
    for (final (i, name) in widget.label.ingredients.indexed)
      if (widget.label.corrected[name] case final read?)
        _rows[i]: const Strings().readAs(read),
  };
  final _newRowFocus = FocusNode();

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    _newRowFocus.dispose();
    super.dispose();
  }

  void _add() {
    setState(() => _rows.add(TextEditingController()));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _newRowFocus.requestFocus(),
    );
  }

  void _remove(TextEditingController row) {
    setState(() => _rows.remove(row));
    // The field still uses the controller until this frame ends.
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  void _check() {
    final parser = IngredientParser(widget.services.catalog);
    final names = [
      for (final row in _rows)
        // A row may hold several ingredients after an edit.
        if (row.text.contains(RegExp('[,;(]')))
          ...parser.parse(row.text).ingredients
        else if (row.text.trim().isNotEmpty)
          row.text.trim(),
    ];
    if (names.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(const Strings().addFirst)));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ResultsScreen(services: widget.services, ingredients: names),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const strings = Strings();
    final ignored = widget.label.ignored;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.reviewTitle),
        actions: [
          if (widget.scanned)
            IconButton(
              tooltip: strings.editText,
              icon: const Icon(Icons.notes),
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => ManualEntryScreen(
                    services: widget.services,
                    initialText: widget.sourceText,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 16),
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: 8,
                      bottom: 8,
                    ),
                    child: Text(strings.reviewHelp),
                  ),
                  for (final (i, row) in _rows.indexed)
                    Padding(
                      key: ObjectKey(row),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: row,
                              focusNode:
                                  row.text.isEmpty && i == _rows.length - 1
                                  ? _newRowFocus
                                  : null,
                              minLines: 1,
                              maxLines: 3,
                              textInputAction: TextInputAction.done,
                              decoration: InputDecoration(
                                isDense: true,
                                // The reading stays visible, so that a wrong
                                // correction can be noticed.
                                helperText: _readAs[row],
                                helperMaxLines: 2,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: strings.remove,
                            icon: const Icon(Icons.close),
                            onPressed: () => _remove(row),
                          ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: Text(strings.add),
                    ),
                  ),
                  if (ignored.isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 8, end: 8),
                      child: Text(
                        '${strings.ignored}\n$ignored',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _check,
                  child: Text(strings.check),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
