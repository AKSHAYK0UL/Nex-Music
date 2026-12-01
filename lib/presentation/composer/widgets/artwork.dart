import 'package:flutter/material.dart';

// Gradient artwork thumbnail used for tracks and collections.
class ComposerArtwork extends StatelessWidget {
  const ComposerArtwork({
    super.key,
    required this.colors,
    required this.size,
    this.radius = 10,
    this.icon = Icons.music_note_rounded,
  });

  final List<Color> colors;
  final double size;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final gradientColors = colors.length >= 2
        ? colors.take(2).toList()
        : const [Color(0xFF778899), Color(0xFF445566)];

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.07),
          width: 0.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: -size * 0.22,
              right: -size * 0.18,
              child: Container(
                width: size * 0.68,
                height: size * 0.68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              bottom: -size * 0.32,
              left: -size * 0.2,
              child: Container(
                width: size * 0.75,
                height: size * 0.75,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1,
                  ),
                ),
              ),
            ),
            Icon(
              icon,
              color: Colors.white.withValues(alpha: 0.88),
              size: size * 0.34,
            ),
          ],
        ),
      ),
    );
  }
}
