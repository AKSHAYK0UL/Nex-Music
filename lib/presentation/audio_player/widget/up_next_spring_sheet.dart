import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/core/ui_component/animatedtext.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/helper_function/general/thumbnail.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_visuals.dart';

class UpNextSheetController {
  UpNextSheetController._();
  static final UpNextSheetController instance = UpNextSheetController._();

  VoidCallback? _closeCallback;
  ValueListenable<double>? _progressListenable;

  void attach({
    required VoidCallback closeCallback,
    required ValueListenable<double> progressListenable,
  }) {
    _closeCallback = closeCallback;
    _progressListenable = progressListenable;
  }

  void detach(VoidCallback closeCallback) {
    if (_closeCallback == closeCallback) {
      _closeCallback = null;
      _progressListenable = null;
    }
  }

  bool get isOpen => (_progressListenable?.value ?? 0.0) > 0.02;

  //Closes the spring queue sheet if it is currently attached & open.
  bool closeIfOpen() {
    final cb = _closeCallback;
    if (cb != null && isOpen) {
      cb();
      return true;
    }
    return false;
  }
}

class UpNextMiniHeaderBar extends StatelessWidget {
  static const double headerHeight = 72.0;

  final ValueListenable<double> progressListenable;
  final Songmodel fallbackSong;
  final VoidCallback onClose;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;

  const UpNextMiniHeaderBar({
    super.key,
    required this.progressListenable,
    required this.fallbackSong,
    required this.onClose,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  Songmodel _songFrom(SongstreamState state) {
    if (state is LoadingState) return state.songData;
    if (state is PlayingState) return state.songData;
    if (state is PausedState) return state.songData;
    return fallbackSong;
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: topPad,
      left: 0,
      right: 0,
      height: headerHeight,
      child: ValueListenableBuilder<double>(
        valueListenable: progressListenable,
        builder: (context, p, child) {
          final opacity = p.clamp(0.0, 1.0);
          return IgnorePointer(
            ignoring: p < 0.08,
            child: Opacity(
              opacity: opacity,
              child: child,
            ),
          );
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onClose,
          onVerticalDragStart: onDragStart,
          onVerticalDragUpdate: onDragUpdate,
          onVerticalDragEnd: onDragEnd,
          child: Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: Row(
              children: [
                // Reserve space for the morphed 48x48 artwork at left: 16
                const SizedBox(width: 76.0),
                Expanded(
                  child: BlocBuilder<SongstreamBloc, SongstreamState>(
                    buildWhen: (prev, curr) =>
                        _songFrom(prev).vId != _songFrom(curr).vId,
                    builder: (context, state) {
                      final song = _songFrom(state);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          animatedText(
                            text: song.songName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          animatedText(
                            text: song.artist.name,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                _CompactHeaderPlayPauseButton(
                  onTapPlayPause: () {
                    context.read<SongstreamBloc>().add(PlayPauseEvent());
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactHeaderPlayPauseButton extends StatelessWidget {
  final VoidCallback onTapPlayPause;

  const _CompactHeaderPlayPauseButton({
    required this.onTapPlayPause,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SongstreamBloc, SongstreamState>(
      builder: (context, state) {
        final bloc = context.read<SongstreamBloc>();
        final isLoading = state is LoadingState ||
            (state is! ErrorState &&
                state is! PausedState &&
                !bloc.getSongLoaded &&
                bloc.getCurrentSongData != null);
        final isPaused = state is PausedState ||
            state is SongstreamInitial ||
            state is ErrorState;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isLoading ? null : onTapPlayPause,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                    )
                  : Icon(
                      isPaused
                          ? CupertinoIcons.play_fill
                          : CupertinoIcons.pause_fill,
                      color: Colors.white,
                      size: 24,
                    ),
            ),
          ),
        );
      },
    );
  }
}

class UpNextMorphedArtwork extends StatelessWidget {
  final ValueListenable<double> progressListenable;
  final ValueListenable<bool> isLyricsViewListenable;
  final Songmodel fallbackSong;
  final double screenW;
  final double screenH;
  final double startPosterHeight;

  const UpNextMorphedArtwork({
    super.key,
    required this.progressListenable,
    required this.isLyricsViewListenable,
    required this.fallbackSong,
    required this.screenW,
    required this.screenH,
    required this.startPosterHeight,
  });

  Songmodel _songFrom(SongstreamState state) {
    if (state is LoadingState) return state.songData;
    if (state is PlayingState) return state.songData;
    if (state is PausedState) return state.songData;
    return fallbackSong;
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;

    // Constant artwork widget subtree across animation frames (rebuilds only on song change).
    final artworkChild = BlocBuilder<SongstreamBloc, SongstreamState>(
      buildWhen: (prev, curr) {
        final prevSong = _songFrom(prev);
        final currSong = _songFrom(curr);
        return prevSong.vId != currSong.vId ||
            prevSong.thumbnail != currSong.thumbnail;
      },
      builder: (context, state) {
        final currentSong = _songFrom(state);
        final quality = HiveDataBaseSingleton.instance.getData.thumbnailQuality;
        final highResUrl =
            currentSong.isLocal || quality == ThumbnailQuality.low
                ? currentSong.thumbnail
                : getHighResThumbnail(
                    currentSong.thumbnail,
                    videoId: currentSong.vId,
                    quality: quality,
                  );

        return LayoutBuilder(
          builder: (context, constraints) {
            return AudioPlayerPosterImage(
              imageUrl: highResUrl,
              fallbackUrl: currentSong.thumbnail,
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              isLocal: currentSong.isLocal,
            );
          },
        );
      },
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation:
              Listenable.merge([progressListenable, isLyricsViewListenable]),
          child: artworkChild,
          builder: (context, child) {
            final p = progressListenable.value.clamp(0.0, 1.0);
            if (p <= 0.001) {
              return const SizedBox.shrink();
            }

            final isFromLyrics = isLyricsViewListenable.value;

            final double startLeft = isFromLyrics ? 24.0 : 0.0;
            final double startTop = isFromLyrics ? topPad + 25.0 : 0.0;
            final double startW = isFromLyrics ? 46.0 : screenW;
            final double startH = isFromLyrics ? 46.0 : startPosterHeight;
            final double startRadius = isFromLyrics ? 8.0 : 0.0;

            const double endLeft = 16.0;
            final double endTop =
                topPad + (UpNextMiniHeaderBar.headerHeight - 48.0) / 2.0;
            const double endSize = 48.0;
            const double endRadius = 8.0;

            final double left = lerpDouble(startLeft, endLeft, p)!;
            final double top = lerpDouble(startTop, endTop, p)!;
            final double width = lerpDouble(startW, endSize, p)!;
            final double height = lerpDouble(startH, endSize, p)!;
            final double radius = lerpDouble(startRadius, endRadius, p)!;

            // Only show container shadow once settled near the compact MiniPlayer slot
            // so edge-feathered intermediate frames do not reveal a hard shadow box.
            final double shadowWeight =
                isFromLyrics ? p : ((p - 0.72) / 0.28).clamp(0.0, 1.0);

            Widget artWidget = ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: child,
            );

            if (!isFromLyrics) {
              final double midArc = math.sin(p * math.pi).clamp(0.0, 1.0);
              final double bottomFade = (0.22 * (1.0 - p)).clamp(0.0, 0.45);
              final double topFade = (0.08 * midArc).clamp(0.0, 0.25);
              final double sideFade = (0.10 * midArc).clamp(0.0, 0.25);

              if (bottomFade > 0.002 || topFade > 0.002) {
                final double topStop = topFade;
                final double bottomStop =
                    (1.0 - bottomFade).clamp(topStop + 0.01, 1.0);
                artWidget = ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      topStop > 0.002 ? Colors.transparent : Colors.black,
                      Colors.black,
                      Colors.black,
                      bottomFade > 0.002 ? Colors.transparent : Colors.black,
                    ],
                    stops: [0.0, topStop, bottomStop, 1.0],
                  ).createShader(rect),
                  child: artWidget,
                );
              }

              if (sideFade > 0.002) {
                artWidget = ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: const [
                      Colors.transparent,
                      Colors.black,
                      Colors.black,
                      Colors.transparent,
                    ],
                    stops: [0.0, sideFade, 1.0 - sideFade, 1.0],
                  ).createShader(rect),
                  child: artWidget,
                );
              }
            }

            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: top,
                  width: width,
                  height: height,
                  child: Container(
                    decoration: shadowWeight <= 0.01
                        ? null
                        : BoxDecoration(
                            borderRadius: BorderRadius.circular(radius),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: 0.32 * shadowWeight),
                                blurRadius: 12 * shadowWeight,
                                offset: Offset(0, 4 * shadowWeight),
                              ),
                            ],
                          ),
                    child: artWidget,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
