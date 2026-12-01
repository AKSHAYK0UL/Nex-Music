import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

// The branded gradient icon used as the Composer avatar.
class ComposerMark extends StatelessWidget {
  const ComposerMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFF8290),
            ComposerPalette.accent,
            Color(0xFFFF784B),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.31),
        boxShadow: size > 40
            ? [
                BoxShadow(
                  color: ComposerPalette.accent.withValues(alpha: 0.2),
                  blurRadius: 17,
                  offset: const Offset(0, 7),
                ),
              ]
            : null,
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: size * 0.53,
      ),
    );
  }
}
