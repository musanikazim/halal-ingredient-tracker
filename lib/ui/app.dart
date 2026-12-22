import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import 'home_screen.dart';
import 'services.dart';
import 'theme.dart';

class HalalCheckerApp extends StatefulWidget {
  const HalalCheckerApp({super.key, required this.load});

  final Future<Services> Function() load;

  @override
  State<HalalCheckerApp> createState() => _HalalCheckerAppState();
}

class _HalalCheckerAppState extends State<HalalCheckerApp> {
  late Future<Services> _services = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<Services>(
    future: _services,
    builder: (context, snapshot) {
      final services = snapshot.data;
      if (services == null) return _app(null, _Opening(snapshot, _retry));
      return ValueListenableBuilder(
        valueListenable: services.language,
        builder: (_, code, _) => _app(code, HomeScreen(services: services)),
      );
    },
  );

  void _retry() => setState(() {
    _services = widget.load();
  });

  Widget _app(String? language, Widget home) => MaterialApp(
    onGenerateTitle: (context) => Strings.of(context).appName,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    locale: language == null ? null : Locale(language),
    supportedLocales: Strings.locales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: home,
  );
}

/// Shown until the database is open.
class _Opening extends StatelessWidget {
  const _Opening(this.snapshot, this.onRetry);

  final AsyncSnapshot<Services> snapshot;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = Strings.of(context);
    final failed =
        snapshot.hasError && snapshot.connectionState == ConnectionState.done;
    return Scaffold(
      body: failed
          ? MessageView(
              icon: Icons.error_outline,
              title: strings.databaseErrorTitle,
              message: strings.databaseError,
              action: strings.tryAgain,
              onAction: onRetry,
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

/// A centred message with one button, for errors and empty states.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 16),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }
}
