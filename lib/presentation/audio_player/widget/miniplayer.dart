import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/core/ui_component/animatedtext.dart';
import 'package:nex_music/core/ui_component/cacheimage.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/enum/song_miniplayer_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/core/theme/app_colors.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_transition.dart';

ThumbnailQuality quality = ThumbnailQuality.low;

class MiniPlayer extends StatefulWidget {
  final double screenSize;
  final bool isOverlayPreview;

  const MiniPlayer({
    super.key,
    required this.screenSize,
    this.isOverlayPreview = false,
  });

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  final HiveDataBaseSingleton _dataBaseSingleton =
      HiveDataBaseSingleton.instance;
  final GlobalKey _barKey = GlobalKey();
  final GlobalKey _artworkKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    quality = _dataBaseSingleton.getData.thumbnailQuality;
    if (!widget.isOverlayPreview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AudioPlayerSheetController.instance.registerMiniPlayer(
          barKey: _barKey,
          artworkKey: _artworkKey,
          hasBottomNavBelow: false,
        );
      });
    }
  }

  @override
  void dispose() {
    if (!widget.isOverlayPreview) {
      AudioPlayerSheetController.instance.unregisterMiniPlayer(_barKey);
    }
    super.dispose();
  }

  void _openAudioPlayer(Songmodel songData) {
    AudioPlayerSheetController.instance.openPlayer(
      context: context,
      routeData: {
        "songindex": context.read<SongstreamBloc>().getFirstSongPlayedIndex,
        'songdata': songData,
        'route': SongMiniPlayerRoute.miniPlayerRoute,
        "quality": quality,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkNavBar : AppColors.lightNavBar;
    final titleColor = theme.colorScheme.onSurface;
    final subtitleColor = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final dividerColor = theme.dividerColor;
    const kAppleAccent = Color(0xFFFA2D48);

    return BlocBuilder<SongstreamBloc, SongstreamState>(
      builder: (context, state) {
        if (state is CloseMiniPlayerState) {
          return const SizedBox();
        }
        Songmodel? songData;

        if (state is PlayingState) {
          songData = state.songData;
        } else if (state is PausedState) {
          songData = state.songData;
        } else if (state is LoadingState) {
          songData = state.songData;
        }

        if (songData != null) {
          final currentSong = songData;
          final barContent = Container(
            key: widget.isOverlayPreview ? null : _barKey,
            height: 64,
            decoration: BoxDecoration(
              color: widget.isOverlayPreview ? Colors.transparent : bgColor,
              border: Border(
                top: BorderSide(color: dividerColor, width: 0.5),
              ),
              boxShadow: widget.isOverlayPreview
                  ? null
                  : [
                      BoxShadow(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.05),
                        offset: const Offset(0, -1),
                        blurRadius: 2,
                      )
                    ],
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      Container(
                        key: widget.isOverlayPreview ? null : _artworkKey,
                        decoration: widget.isOverlayPreview
                            ? null
                            : BoxDecoration(
                                color: bgColor,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.1),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: widget.isOverlayPreview
                                ? const SizedBox.shrink()
                                : cacheImage(
                                    imageUrl: currentSong.thumbnail,
                                    width: 48,
                                    height: 48,
                                    islocal: currentSong.isLocal,
                                  ),
                          ),
                        ),
                      ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              animatedText(
                                text: songData.songName,
                                style: TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: titleColor,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              animatedText(
                                text: songData.artist.name,
                                style: TextStyle(
                                  fontFamily: '.SF Pro Text',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                  color: subtitleColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (state is LoadingState ||
                                context.read<SongstreamBloc>().isSongLoading)
                              Container(
                                width: 20,
                                height: 20,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 15),
                                child: CircularProgressIndicator(
                                  strokeWidth: 4,
                                  color: titleColor,
                                ),
                              )
                            else
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(
                                  state is PlayingState
                                      ? CupertinoIcons.pause_fill
                                      : CupertinoIcons.play_fill,
                                  color: titleColor,
                                  size: 26,
                                ),
                                onPressed: () {
                                  context
                                      .read<SongstreamBloc>()
                                      .add(PlayPauseEvent());
                                },
                              ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(
                                CupertinoIcons.forward_fill,
                                color: titleColor,
                                size: 26,
                              ),
                              onPressed: () {
                                context
                                    .read<SongstreamBloc>()
                                    .add(PlayNextSongEvent());
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  StreamBuilder<Duration>(
                    stream: context.read<SongstreamBloc>().songPosition,
                    builder: (context, snapshot) {
                      final duration =
                          context.read<SongstreamBloc>().songDuration;
                      final position = snapshot.data ?? Duration.zero;
                      final sliderValue = duration.inMilliseconds > 0
                          ? (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0.0, 1.0)
                          : 0.0;
                      return Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(
                          value: sliderValue,
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(kAppleAccent),
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.15),
                          minHeight: 2,
                        ),
                      );
                    },
                  ),
                ],
              ),
            );

          if (widget.isOverlayPreview) {
            return barContent;
          }

          return ValueListenableBuilder<bool>(
            valueListenable: AudioPlayerSheetController.instance.isSheetActive,
            builder: (context, sheetActive, child) {
              return Opacity(
                opacity: sheetActive ? 0.0 : 1.0,
                child: child,
              );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openAudioPlayer(currentSong),
              onVerticalDragStart: (details) {
                AudioPlayerSheetController.instance.startDragFromMiniPlayer(
                  details,
                  context: context,
                  songData: currentSong,
                  songIndex:
                      context.read<SongstreamBloc>().getFirstSongPlayedIndex,
                  quality: quality,
                );
              },
              onVerticalDragUpdate:
                  AudioPlayerSheetController.instance.updateDrag,
              onVerticalDragEnd: AudioPlayerSheetController.instance.endDrag,
              child: barContent,
            ),
          );
        }
        return const SizedBox();
      },
    );
  }
}
