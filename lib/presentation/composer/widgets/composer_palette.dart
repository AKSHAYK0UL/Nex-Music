import 'package:flutter/material.dart';

// Internal design-system palette for the Composer feature.
class ComposerPalette {
  const ComposerPalette(this.isDark);

  final bool isDark;

  static ComposerPalette of(BuildContext context) =>
      ComposerPalette(Theme.of(context).brightness == Brightness.dark);

  static const accent = Color(0xFFFA233B);

  Color get background =>
      isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  Color get card =>
      isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
  Color get elevated =>
      isDark ? const Color(0xFF2C2C2E) : const Color(0xFFFFFFFF);
  Color get fill =>
      isDark ? const Color(0xFF38383A) : const Color(0xFFE9E9EE);
  Color get label =>
      isDark ? const Color(0xFFF5F5F7) : const Color(0xFF1C1C1E);
  Color get secondary =>
      isDark ? const Color(0xFFAEAEB2) : const Color(0xFF77777D);
  Color get tertiary =>
      isDark ? const Color(0xFF8E8E93) : const Color(0xFF98989D);
  Color get separator =>
      isDark ? const Color(0xFF38383A) : const Color(0xFFE5E5EA);
  Color get accentWash => accent.withValues(alpha: isDark ? 0.18 : 0.09);
}
