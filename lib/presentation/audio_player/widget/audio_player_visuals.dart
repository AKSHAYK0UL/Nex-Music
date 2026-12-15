import 'dart:io';
import 'dart:ui' show ImageFilter, TileMode;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_transition.dart';

// Cached poster image with local-file and fallback support.
class AudioPlayerPosterImage extends StatelessWidget {
  final String imageUrl;
  final String? fallbackUrl;
  final double width;
  final double height;
  final bool isLocal;

  const AudioPlayerPosterImage({
    super.key,
    required this.imageUrl,
    required this.width,
    required this.height,
    this.fallbackUrl,
    this.isLocal = false,
  });

  Widget _placeholder() => Image.asset(
        'assets/imageplaceholder.png',
        width: width,
        height: height,
        fit: BoxFit.cover,
      );

  Widget _fallbackImage() {
    if (fallbackUrl == null ||
        fallbackUrl!.isEmpty ||
        fallbackUrl == imageUrl) {
      return _placeholder();
    }

    return CachedNetworkImage(
      imageUrl: fallbackUrl!,
      width: width,
      height: height,
      fit: BoxFit.cover,
      placeholder: (_, __) => _placeholder(),
      errorWidget: (_, __, ___) => _placeholder(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLocal) {
      return Image.file(
        File(imageUrl),
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      placeholder: (_, __) => _fallbackImage(),
      errorWidget: (_, __, ___) => _fallbackImage(),
    );
  }
}

// Full-screen poster with sharp artwork over a blurred fill.
class AudioPlayerPosterBackdrop extends StatelessWidget {
  // Builds artwork for the requested size.
  final Widget Function(double width, double height) imageBuilder;

  // Height of the sharp artwork.
  final double artHeight;

  // How much of the bottom of the sharp artwork fades out (0..1).
  final double fadeFraction;

  // Optional key to crossfade artwork when the active song changes.
  final Key? posterKey;

  // Optional 0..1 Up Next queue sheet progress fades out the sharp top poster
  // while leaving the full-screen blurred backdrop intact behind the queue.
  final ValueListenable<double>? queueProgress;

  const AudioPlayerPosterBackdrop({
    super.key,
    required this.imageBuilder,
    required this.artHeight,
    this.fadeFraction = 0.22,
    this.posterKey,
    this.queueProgress,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final solidStop = (1.0 - fadeFraction).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: ClipRect(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: 40,
                    sigmaY: 40,
                    tileMode: TileMode.mirror,
                  ),
                  child: Transform.scale(
                    scale: 1.3,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: SizedBox(
                        key: posterKey,
                        width: width,
                        height: height,
                        child: imageBuilder(width, height),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: artHeight,
              child: ValueListenableBuilder<bool>(
                valueListenable:
                    AudioPlayerSheetController.instance.showSharpPosterInBody,
                builder: (context, showSharp, child) {
                  return Opacity(
                    opacity: showSharp ? 1.0 : 0.0,
                    child: child,
                  );
                },
                child: ShaderMask(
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
                  child: Builder(
                    builder: (context) {
                      final posterChild = AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: SizedBox(
                          key: posterKey,
                          width: width,
                          height: artHeight,
                          child: imageBuilder(width, artHeight),
                        ),
                      );
                      final qp = queueProgress;
                      if (qp == null) return posterChild;
                      return ValueListenableBuilder<double>(
                        valueListenable: qp,
                        child: posterChild,
                        builder: (context, p, child) {
                          return Opacity(
                            opacity: p <= 0.001 ? 1.0 : 0.0,
                            child: child,
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Progressive frosted glass layer anchored to the bottom of the screen.
class AudioPlayerFrostedBottomOverlay extends StatelessWidget {
  final double height;
  final int layers;
  final double sigmaPerLayer;

  const AudioPlayerFrostedBottomOverlay({
    super.key,
    required this.height,
    this.layers = 1,
    this.sigmaPerLayer = 16.0,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShaderMask(
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.65),
                    Colors.black,
                  ],
                  stops: const [0.0, 0.25, 1.0],
                ).createShader(bounds),
                blendMode: BlendMode.dstIn,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = 0; i < layers; i++)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: height * (layers - i) / layers,
                        child: ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(
                              sigmaX: sigmaPerLayer,
                              sigmaY: sigmaPerLayer,
                              tileMode: TileMode.clamp,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.18),
                      Colors.black.withValues(alpha: 0.42),
                    ],
                    stops: const [0.0, 0.5, 1.0],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Small translucent view-count pill used by the audio player.
class AudioPlayerViewCountBadge extends StatelessWidget {
  final String label;

  const AudioPlayerViewCountBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final foreground = Colors.white.withValues(alpha: 0.78);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.eye_fill, size: 11, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              height: 1.1,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}
