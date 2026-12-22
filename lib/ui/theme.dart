import 'package:material_ui/material_ui.dart';

import '../core/models.dart';

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF14695A),
    brightness: brightness,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  return ThemeData(
    colorScheme: scheme,
    appBarTheme: const AppBarTheme(centerTitle: false),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: buttonShape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// Colours for a status. Text and icons always repeat the meaning, so colour
/// is never the only signal.
class StatusStyle {
  const StatusStyle(this.icon, this.foreground, this.background);

  final IconData icon;
  final Color foreground;
  final Color background;

  static StatusStyle of(
    BuildContext context,
    HalalStatus status, [
    Risk? risk,
  ]) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (status) {
      HalalStatus.halal => StatusStyle(
        Icons.check_circle,
        dark ? const Color(0xFF86DBA0) : const Color(0xFF14602F),
        dark ? const Color(0xFF12331F) : const Color(0xFFE0F4E6),
      ),
      HalalStatus.haram => StatusStyle(
        Icons.cancel,
        dark ? const Color(0xFFFFB3AB) : const Color(0xFFA1201A),
        dark ? const Color(0xFF471714) : const Color(0xFFFDE5E3),
      ),
      HalalStatus.mashbooh when risk == Risk.high => StatusStyle(
        Icons.warning,
        dark ? const Color(0xFFFFB77C) : const Color(0xFF974100),
        dark ? const Color(0xFF4A2300) : const Color(0xFFFFE3CC),
      ),
      HalalStatus.mashbooh => StatusStyle(
        Icons.error,
        dark ? const Color(0xFFF5CB62) : const Color(0xFF7A5200),
        dark ? const Color(0xFF3A2C08) : const Color(0xFFFFF1CC),
      ),
      HalalStatus.unknown => StatusStyle(
        Icons.help,
        dark ? const Color(0xFFC9CDD2) : const Color(0xFF4A5057),
        dark ? const Color(0xFF2B2F33) : const Color(0xFFECEEF0),
      ),
    };
  }
}
