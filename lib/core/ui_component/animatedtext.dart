import 'package:flutter/material.dart';
import 'package:text_scroll/text_scroll.dart';

Widget animatedText({
  required String text,
  required TextStyle style,
  bool animate = true,
}) {
  if (!animate) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  return Builder(
    builder: (context) {
      final mergedStyle = DefaultTextStyle.of(context).style.merge(style);
      final textScaler = MediaQuery.textScalerOf(context);

      return NotificationListener<ScrollNotification>(
        onNotification: (_) => true,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (Rect bounds) {
            if (bounds.isEmpty) {
              return const LinearGradient(
                colors: [Colors.white, Colors.white],
              ).createShader(bounds);
            }

            final painter = TextPainter(
              text: TextSpan(text: text, style: mergedStyle),
              maxLines: 1,
              textDirection: TextDirection.ltr,
              textScaler: textScaler,
            )..layout();

            if (painter.width <= bounds.width + 1.0) {
              return const LinearGradient(
                colors: [Colors.white, Colors.white],
              ).createShader(bounds);
            }

            final fadeWidth = (bounds.width * 0.18).clamp(0.0, 24.0);
            final fadeStart =
                ((bounds.width - fadeWidth) / bounds.width).clamp(0.0, 1.0);

            return LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: const [
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, fadeStart, 1.0],
            ).createShader(bounds);
          },
          child: TextScroll(
            text,
            mode: TextScrollMode.endless,
            velocity: const Velocity(pixelsPerSecond: Offset(30, 0)),
            delayBefore: const Duration(seconds: 2),
            pauseBetween: const Duration(seconds: 3),
            style: style,
            textAlign: TextAlign.left,
            textDirection: TextDirection.ltr,
          ),
        ),
      );
    },
  );
}
