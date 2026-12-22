import 'package:material_ui/material_ui.dart';

import '../core/parser.dart';
import '../l10n/strings.dart';
import 'review_screen.dart';
import 'services.dart';

/// Type or paste an ingredient list. Also used to correct scanned text.
class ManualEntryScreen extends StatefulWidget {
  const ManualEntryScreen({
    super.key,
    required this.services,
    this.initialText = '',
  });

  final Services services;
  final String initialText;

  @override
  State<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends State<ManualEntryScreen> {
  late final _text = TextEditingController(text: widget.initialText);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _continue() {
    final label = IngredientParser(widget.services.catalog).parse(_text.text);
    if (label.ingredients.isEmpty) {
      setState(() => _error = Strings.of(context).enterEmpty);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewScreen(
          services: widget.services,
          label: label,
          sourceText: _text.text,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.enterTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  autofocus: widget.initialText.isEmpty,
                  expands: true,
                  maxLines: null,
                  maxLength: 5000,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  // Ingredient names are in English in either language.
                  textDirection: _text.text.isEmpty ? null : TextDirection.ltr,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(
                    hintText: strings.enterHint,
                    errorText: _error,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _continue, child: Text(strings.next)),
            ],
          ),
        ),
      ),
    );
  }
}
