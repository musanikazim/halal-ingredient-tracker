import 'package:material_ui/material_ui.dart';

import '../core/spoken_names.dart';
import '../l10n/strings.dart';
import '../speech/speech_service.dart';
import 'ingredient_card.dart';
import 'results_screen.dart';
import 'services.dart';

/// Say ingredients in English or Urdu. The user confirms what was heard before
/// anything is checked.
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key, required this.services});

  final Services services;

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

enum _Phase { idle, preparing, listening }

class _VoiceScreenState extends State<VoiceScreen> {
  var _language = SpokenLanguage.english;
  var _phase = _Phase.idle;
  String? _problem;

  /// Whether the last sentence was recognised on the phone for certain.
  bool? _wasOffline;
  final _items = <SpokenItem>[];

  /// The list was checked, so the next sentence starts a new one.
  var _checked = false;

  /// Items of the last sentence, which another guess can replace.
  List<SpokenItem> _last = const [];
  List<List<SpokenItem>> _others = const [];

  /// Languages for which the user allowed the phone's speech service, until
  /// this screen is closed.
  final _allowed = <SpokenLanguage>{};

  SpeechService get _speech => widget.services.speech;

  @override
  void dispose() {
    if (_phase != _Phase.idle) _speech.cancel().ignore();
    super.dispose();
  }

  Future<void> _listen() async {
    const strings = Strings();
    final language = _language;
    setState(() {
      _phase = _Phase.preparing;
      _problem = null;
    });
    String? problem;
    try {
      final support = await _speech.support(language);
      if (!mounted) return;
      if (support == SpeechSupport.none) {
        problem = strings.noSpeech(language);
        return;
      }
      final offline = support == SpeechSupport.offline;
      if (!offline && !_allowed.contains(language)) {
        if (!await _agree(language, support)) return;
        _allowed.add(language);
      }
      if (!mounted) return;
      setState(() => _phase = _Phase.listening);
      final guesses = await _speech.listen(language, offline: offline);
      if (!mounted) return;
      final (best, others) = widget.services.spokenNames.choose(guesses);
      if (best.isEmpty) {
        problem = strings.speechProblem(SpeechProblem.nothingHeard, language);
        return;
      }
      if (_checked) _items.clear();
      _checked = false;
      _wasOffline = offline;
      _others = others;
      _addSentence(best);
    } on SpeechException catch (e) {
      problem = strings.speechProblem(e.problem, language);
    } finally {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _problem = problem;
        });
      }
    }
  }

  /// Asks before any sound may leave the phone.
  Future<bool> _agree(SpokenLanguage language, SpeechSupport support) async {
    const strings = Strings();
    final canDownload = support == SpeechSupport.download;
    final answer = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.serviceTitle(language)),
        content: SingleChildScrollView(
          child: Text(
            strings.serviceConsent(language, canDownload: canDownload),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(strings.notNow),
          ),
          if (canDownload)
            TextButton(
              onPressed: () => Navigator.of(context).pop('download'),
              child: Text(strings.download),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('use'),
            child: Text(strings.useService),
          ),
        ],
      ),
    );
    if (answer == 'download') {
      await _speech.download(language);
      if (mounted) showNote(context, strings.downloadStarted);
    }
    return answer == 'use';
  }

  void _addSentence(List<SpokenItem> sentence) {
    _last = [
      for (final item in sentence)
        if (!_items.any((i) => i.name.toLowerCase() == item.name.toLowerCase()))
          item,
    ];
    // Newest first, so that it is in view.
    _items.insertAll(0, _last);
  }

  void _useOther(List<SpokenItem> other) => setState(() {
    _items.removeWhere(_last.contains);
    _others = const [];
    _addSentence(other);
  });

  void _remove(SpokenItem item) => setState(() {
    _items.remove(item);
    if (_items.isEmpty) _others = const [];
  });

  void _check() {
    _checked = true;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          services: widget.services,
          ingredients: [for (final item in _items) item.name],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const strings = Strings();
    final theme = Theme.of(context);
    final listening = _phase == _Phase.listening;
    return Scaffold(
      appBar: AppBar(title: Text(strings.voiceTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SegmentedButton<SpokenLanguage>(
                    segments: [
                      for (final l in SpokenLanguage.values)
                        ButtonSegment(
                          value: l,
                          label: Text(strings.language(l)),
                        ),
                    ],
                    selected: {_language},
                    onSelectionChanged: _phase == _Phase.idle
                        ? (v) => setState(() {
                            _language = v.single;
                            _problem = null;
                          })
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(strings.voiceHelp(_language)),
                  const SizedBox(height: 24),
                  Center(
                    child: IconButton.filled(
                      tooltip: listening
                          ? strings.stopListening
                          : strings.startListening,
                      iconSize: 48,
                      padding: const EdgeInsets.all(24),
                      onPressed: switch (_phase) {
                        _Phase.idle => _listen,
                        _Phase.preparing => null,
                        _Phase.listening => () => _speech.stop().ignore(),
                      },
                      icon: Icon(listening ? Icons.stop : Icons.mic),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(switch (_phase) {
                      _Phase.idle => _problem ?? '',
                      _Phase.preparing => strings.preparing,
                      _Phase.listening => strings.listening,
                    }, textAlign: TextAlign.center),
                  ),
                  if (_items.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(strings.youSaid, style: theme.textTheme.titleMedium),
                    Text(strings.voiceCheckFirst),
                    const SizedBox(height: 8),
                    for (final item in _items)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.heardAs(item.heard, item.english)),
                        subtitle: item.english == null
                            ? Text(strings.notListed)
                            : null,
                        trailing: IconButton(
                          tooltip: strings.remove,
                          icon: const Icon(Icons.close),
                          onPressed: () => _remove(item),
                        ),
                      ),
                    if (_others.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(strings.orDidYouSay),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final other in _others)
                            ActionChip(
                              label: Text(
                                other
                                    .map(
                                      (i) =>
                                          strings.heardAs(i.heard, i.english),
                                    )
                                    .join(', '),
                              ),
                              onPressed: () => _useOther(other),
                            ),
                        ],
                      ),
                    ],
                    if (_wasOffline case final offline?)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          offline ? strings.voiceOffline : strings.voiceService,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _items.isEmpty || _phase != _Phase.idle
                      ? null
                      : _check,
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
