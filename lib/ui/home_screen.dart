import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../l10n/strings.dart';
import 'browse_screen.dart';
import 'camera_screen.dart';
import 'manual_entry_screen.dart';
import 'services.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.services});

  final Services services;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = Strings.of(context);
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () =>
                services.language.value = strings.isUrdu ? 'en' : 'ur',
            icon: const Icon(Icons.language),
            label: Text(strings.otherLanguage),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    strings.appName,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(strings.tagline, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: () => open(CameraScreen(services: services)),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(strings.scan),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () =>
                        open(ManualEntryScreen(services: services)),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(strings.enterManually),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => open(BrowseScreen(services: services)),
                    icon: const Icon(Icons.list),
                    label: Text(strings.browse),
                  ),
                  const SizedBox(height: 32),
                  for (final status in HalalStatus.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            StatusStyle.of(context, status).icon,
                            color: StatusStyle.of(context, status).foreground,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: '${strings.status(status)}  ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                children: [
                                  TextSpan(
                                    text: strings.statusMeaning(status),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  Text(
                    strings.notCertification,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
