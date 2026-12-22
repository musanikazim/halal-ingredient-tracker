import 'package:material_ui/material_ui.dart';

import '../core/parser.dart';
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
      setState(() => _error = 'Enter at least one ingredient.');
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
    return Scaffold(
      appBar: AppBar(title: const Text('Enter ingredients')),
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
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    hintText:
                        'Type or paste the list.\n'
                        'Example: sugar, gelatin, E471',
                    errorText: _error,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _continue, child: const Text('Continue')),
            ],
          ),
        ),
      ),
    );
  }
}
