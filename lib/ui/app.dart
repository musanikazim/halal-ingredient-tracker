import 'package:material_ui/material_ui.dart';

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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Halal Ingredient Checker',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: FutureBuilder<Services>(
        future: _services,
        builder: (context, snapshot) {
          if (snapshot.hasData) return HomeScreen(services: snapshot.data!);
          if (snapshot.hasError) {
            return Scaffold(
              body: MessageView(
                icon: Icons.error_outline,
                title: 'The ingredient database could not be opened',
                message:
                    'Free some storage space, then try again. If that '
                    'does not help, reinstall the app.',
                action: 'Try again',
                onAction: () => setState(() {
                  _services = widget.load();
                }),
              ),
            );
          }
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        },
      ),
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
