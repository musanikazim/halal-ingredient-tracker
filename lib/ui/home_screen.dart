import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'camera_screen.dart';
import 'manual_entry_screen.dart';
import 'services.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.services});

  final Services services;

  static const _meanings = {
    HalalStatus.halal: 'Permitted by the sources cited',
    HalalStatus.haram: 'Forbidden',
    HalalStatus.mashbooh: 'Doubtful: depends on the source or process',
    HalalStatus.unknown: 'No reliable ruling found',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    return Scaffold(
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
                    'Halal Ingredient Checker',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Check the ingredients on a food label. Works offline.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    onPressed: () => open(CameraScreen(services: services)),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Scan ingredients'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () =>
                        open(ManualEntryScreen(services: services)),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Enter manually'),
                  ),
                  const SizedBox(height: 40),
                  for (final MapEntry(:key, :value) in _meanings.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            StatusStyle.of(context, key).icon,
                            color: StatusStyle.of(context, key).foreground,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: '${key.label}  ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                                children: [
                                  TextSpan(
                                    text: value,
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
                    'This app checks ingredient names. It does not certify '
                    'products and it is not a fatwa.',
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
