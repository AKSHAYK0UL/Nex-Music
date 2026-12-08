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
      curve: const Cubic(0.16, 1.0, 0.3, 1.0),
      reverseCurve: const Cubic(0.16, 1.0, 0.3, 1.0),
    );

    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        final radius = lerpDouble(8.0, 0.0, t) ?? 0.0;
        final fade = 0.22 * t;
        final solidStop = (1.0 - fade).clamp(0.0, 1.0);

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24 * (1.0 - t)),
                blurRadius: 20 * (1.0 - t),
                offset: Offset(0, 6 * (1.0 - t)),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: fade <= 0.005
                ? child
                : ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0.0, solidStop, 1.0],
                    ).createShader(rect),
                    child: child,
                  ),
          ),
        );
      },
      child: sourceHero.child,
    );
  }
}
