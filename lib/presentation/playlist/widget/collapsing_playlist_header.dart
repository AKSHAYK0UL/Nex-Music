import 'dart:ui';

import 'package:flutter/material.dart';


abstract final class CollapsingHeaderCurves {
  static const Curve searchCollapse = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve searchExpand = Curves.easeOutCubic;

  static const Curve _motion = Curves.easeOutCubic;
  static const Curve _blur = Interval(0.04, 0.85, curve: Curves.easeOutCubic);
  static const Curve _contentFade =
      Interval(0.0, 0.42, curve: Curves.easeOutCubic);
  static const Curve _titleFade =
      Interval(0.46, 0.94, curve: Curves.easeOutCubic);
  static const Curve _controlsTheme =
      Interval(0.50, 0.98, curve: Curves.easeInOutCubic);

  static const Curve _bottomVeil =
      Interval(0.0, 0.70, curve: Curves.easeOutCubic);
  static const Curve _midVeil =
      Interval(0.18, 0.90, curve: Curves.easeInOutCubic);
  static const Curve _topVeil = Interval(0.40, 1.0, curve: Curves.easeInCubic);
}

class CollapsingHeaderBackground extends StatelessWidget {
  final Listenable progressListenable;
  final double Function() progressBuilder;
  final Widget artwork;
  final Widget headerContent;

  const CollapsingHeaderBackground({
    super.key,
    required this.progressListenable,
    required this.progressBuilder,
    required this.artwork,
    required this.headerContent,
  });

  @override
  Widget build(BuildContext context) {
    final scaffoldColor = Theme.of(context).scaffoldBackgroundColor;
    final staticArtwork = RepaintBoundary(child: artwork);

    return ClipRect(
      child: ListenableBuilder(
        listenable: progressListenable,
        builder: (context, _) {
          final t = progressBuilder().clamp(0.0, 1.0);
          final motionT = CollapsingHeaderCurves._motion.transform(t);
          final scale = lerpDouble(1.0, 1.09, motionT)!;
          final translateY = lerpDouble(0.0, -24.0, motionT)!;

          final blurSigma = t <= 0.04 || t >= 0.995
              ? 0.0
              : lerpDouble(
                    0.0,
                    18.0,
                    CollapsingHeaderCurves._blur.transform(t),
                  ) ??
                  0.0;

          final bottomAlpha =
              CollapsingHeaderCurves._bottomVeil.transform(t).clamp(0.0, 1.0);
          final midAlpha =
              CollapsingHeaderCurves._midVeil.transform(t).clamp(0.0, 1.0);
          final topAlpha =
              CollapsingHeaderCurves._topVeil.transform(t).clamp(0.0, 1.0);

          final contentT = CollapsingHeaderCurves._contentFade.transform(t);
          final contentOpacity = (1.0 - contentT).clamp(0.0, 1.0);
          final contentScale = lerpDouble(1.0, 0.94, contentT)!;
          final contentTranslateY = lerpDouble(0.0, -20.0, contentT)!;

          final showArtwork = topAlpha < 0.998;
          Widget artworkLayer = Transform.translate(
            offset: Offset(0, translateY),
            child: Transform.scale(
              scale: scale,
              alignment: Alignment.center,
              child: staticArtwork,
            ),
          );

          if (showArtwork && blurSigma > 0.15) {
            artworkLayer = ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
                tileMode: TileMode.clamp,
              ),
              child: artworkLayer,
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: scaffoldColor),
              if (showArtwork) ...[
                artworkLayer,
                // Base dark gradient for crisp white title/button contrast.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.12),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.38),
                        Colors.black.withValues(alpha: 0.85),
                      ],
                      stops: const [0.0, 0.4, 0.7, 1.0],
                    ),
                  ),
                ),
              ],
              // Rising bottom-to-top dissolve into the app bar background.
              if (bottomAlpha > 0.002)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        scaffoldColor.withValues(alpha: topAlpha),
                        scaffoldColor.withValues(alpha: midAlpha),
                        scaffoldColor.withValues(alpha: bottomAlpha),
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              // Header metadata & buttons fade/lift out early before clipping.
              if (contentOpacity > 0.005)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    ignoring: contentOpacity < 0.2,
                    child: Opacity(
                      opacity: contentOpacity,
                      child: Transform.translate(
                        offset: Offset(0, contentTranslateY),
                        child: Transform.scale(
                          scale: contentScale,
                          alignment: Alignment.bottomCenter,
                          child: headerContent,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}


class CollapsingHeaderTitle extends StatelessWidget {
  final Listenable progressListenable;
  final double Function() progressBuilder;
  final String title;

  const CollapsingHeaderTitle({
    super.key,
    required this.progressListenable,
    required this.progressBuilder,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    return ListenableBuilder(
      listenable: progressListenable,
      builder: (context, _) {
        final t = progressBuilder().clamp(0.0, 1.0);
        final titleT = CollapsingHeaderCurves._titleFade.transform(t);
        if (titleT <= 0.005) return const SizedBox.shrink();

        final translateY = lerpDouble(10.0, 0.0, titleT)!;
        return Opacity(
          opacity: titleT,
          child: Transform.translate(
            offset: Offset(0, translateY),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CollapsingGlassIconButton extends StatelessWidget {
  static const double _iconSize = 18;

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color iconColor;
  final double bubbleSize;
  final Listenable? progressListenable;
  final double Function()? progressBuilder;

  const CollapsingGlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor = Colors.white,
    this.bubbleSize = 38,
    this.progressListenable,
    this.progressBuilder,
  });

  Widget _buildButton(BuildContext context, double collapseT) {
    final themeT = CollapsingHeaderCurves._controlsTheme
        .transform(collapseT.clamp(0.0, 1.0));
    final glassStrength = (1.0 - themeT).clamp(0.0, 1.0);
    final collapsedColor = Theme.of(context).colorScheme.onSurface;
    final resolvedIconColor =
        Color.lerp(iconColor, collapsedColor, themeT) ?? iconColor;

    final container = Container(
      width: bubbleSize,
      height: bubbleSize,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14 * glassStrength),
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.32 * glassStrength),
          width: 0.8,
        ),
      ),
      child: Icon(icon, color: resolvedIconColor, size: _iconSize),
    );

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: glassStrength > 0.05
            ? ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 14 * glassStrength,
                    sigmaY: 14 * glassStrength,
                  ),
                  child: container,
                ),
              )
            : container,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (progressListenable == null || progressBuilder == null) {
      return _buildButton(context, 0.0);
    }
    return ListenableBuilder(
      listenable: progressListenable!,
      builder: (context, _) => _buildButton(context, progressBuilder!()),
    );
  }
}
