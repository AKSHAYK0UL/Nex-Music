import 'dart:ui';

import 'package:flutter/material.dart';

// Shared state & Hero flight helper for Apple Music-style MiniPlayer <-> AudioPlayer transitions.
class AudioPlayerTransition {
  AudioPlayerTransition._();

  static const String posterHeroTag = 'active_player_poster';

  //Tracks interactive vertical drag-to-dismiss progress on [AudioPlayerScreen]
  // (0.0 = fully open, 1.0 = dragged to dismiss).
  static final ValueNotifier<double> dragProgress = ValueNotifier<double>(0.0);

  static Widget posterFlightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final Hero sourceHero = toHeroContext.widget as Hero;

    final curved = CurvedAnimation(
      parent: animation,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: const Cubic(0.22, 1.0, 0.36, 1.0),
    );

    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        final radius = lerpDouble(8.0, 0.0, t) ?? 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28 * (1.0 - t * 0.5)),
                blurRadius: 24 * (1.0 - t * 0.4),
                offset: Offset(0, 8 * (1.0 - t)),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: child,
          ),
        );
      },
      child: sourceHero.child,
    );
  }
}
