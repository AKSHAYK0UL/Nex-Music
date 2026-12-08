import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/download_manager_bloc/bloc/download_manager_bloc.dart';
import 'package:nex_music/model/download_task_model.dart';
import 'package:nex_music/bloc/favorites_bloc/bloc/favorites_bloc.dart';
import 'package:nex_music/bloc/sleep_timer_bloc/bloc/sleep_timer_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/bloc/user_playlist_bloc/bloc/user_playlist_bloc.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';
import 'package:nex_music/core/widget/song_options_menu.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/core/ui_component/animatedtext.dart';
import 'package:nex_music/enum/song_miniplayer_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/audio_player/widget/player.dart';
import 'package:nex_music/presentation/audio_player/widget/streambuilder.dart';
import 'package:nex_music/presentation/audio_player/widget/volume_slider.dart';
import 'package:nex_music/presentation/audio_player/widget/sleep_timer_widget.dart';
import 'package:nex_music/presentation/audio_player/widget/sleep_timer_indicator.dart';
import 'package:nex_music/presentation/audio_player/widget/upcoming_songs_bottom_sheet.dart';
import 'package:nex_music/presentation/audio_player/widget/music_lyrics_view.dart';
import 'package:nex_music/service/sleep_timer_service.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/helper_function/general/artist_helper.dart';
import 'package:nex_music/helper_function/general/thumbnail.dart';
import 'package:nex_music/helper_function/audio_player/audio_player_helpers.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_transition.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_visuals.dart';

// Custom widget to detect upward swipes reliably
class _SwipeUpDetector extends StatefulWidget {
  final Widget child;
  final VoidCallback onSwipeUp;

  const _SwipeUpDetector({
    required this.child,
    required this.onSwipeUp,
  });

  @override
  State<_SwipeUpDetector> createState() => _SwipeUpDetectorState();
}

class _SwipeUpDetectorState extends State<_SwipeUpDetector> {
  double? _startY;
  double? _startX;
  double _lowestY = 0;
  DateTime? _startTime;
  DateTime? _lastTriggerTime;

  void _trigger() {
    final now = DateTime.now();
    if (_lastTriggerTime != null &&
        now.difference(_lastTriggerTime!).inMilliseconds < 450) {
      return;
    }
    _lastTriggerTime = now;
    widget.onSwipeUp();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _startY = event.position.dy;
        _startX = event.position.dx;
        _lowestY = event.position.dy;
        _startTime = DateTime.now();
      },
      onPointerMove: (event) {
        if (_startY != null) {
          if (event.position.dy > _lowestY) {
            _lowestY = event.position.dy;
          }
        }
      },
      onPointerUp: (event) {
        if (_startY != null && _startX != null && _startTime != null) {
          final dyTotal = event.position.dy - _startY!;
          final dyFromLowest = event.position.dy - _lowestY;
          final dx = (event.position.dx - _startX!).abs();
          final elapsedMs =
              DateTime.now().difference(_startTime!).inMilliseconds;

          final upwardDist = (-dyTotal).clamp(0.0, double.infinity);
          final upwardFromLowest = (-dyFromLowest).clamp(0.0, double.infinity);
          final effectiveUpward =
              upwardFromLowest > upwardDist ? upwardFromLowest : upwardDist;

          final velocity =
              elapsedMs > 0 ? (effectiveUpward / elapsedMs) * 1000 : 0.0;
          final isVertical = effectiveUpward > dx * 1.2;

          // Trigger only on a deliberate upward swipe or strong upward flick.
          if (isVertical &&
              (effectiveUpward > 90 ||
                  (effectiveUpward > 55 && velocity > 500))) {
            _trigger();
          }
        }
        _startY = null;
        _startX = null;
        _startTime = null;
      },
      onPointerCancel: (_) {
        _startY = null;
        _startX = null;
        _startTime = null;
      },
      child: widget.child,
    );
  }
}

class AudioPlayerScreen extends StatefulWidget {
  static const routeName = "/audioplayer";
  final Map<String, dynamic> routeData;
  const AudioPlayerScreen({super.key, required this.routeData});

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen>
    with TickerProviderStateMixin {
  //  Add a GlobalKey to track the position of the menu button
  final GlobalKey _menuButtonKey = GlobalKey();
  final ValueNotifier<bool> _isLyricsView = ValueNotifier<bool>(false);
  final ValueNotifier<double> _dragOffsetY = ValueNotifier<double>(0.0);
  bool _isUpcomingSheetOpen = false;
  bool _isPopping = false;
  late final AnimationController _lyricsAnimController;
  late final Animation<Offset> _lyricsSlideAnimation;
  late final AnimationController _dragResetController;
  Animation<double>? _dragResetAnim;

  static const double _viewBadgeBottomOffset = 0;

  @override
  void initState() {
    AudioPlayerTransition.dragProgress.value = 0.0;
    _lyricsAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 230),
    );
    _dragResetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _lyricsSlideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 1.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _lyricsAnimController,
        curve: Curves.fastOutSlowIn,
        reverseCurve: Curves.fastOutSlowIn,
      ),
    );

    context.read<UserPlaylistBloc>().add(GetUserPlaylistsEvent());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Songmodel songData = widget.routeData["songdata"] as Songmodel;
      context.read<FavoritesBloc>().add(IsFavoritesEvent(vId: songData.vId));

      // Initialize sleep timer service
      SleepTimerService.instance.initialize(
        context.read<SleepTimerBloc>(),
        context.read<SongstreamBloc>(),
        context,
      );
    });
    super.initState();
  }

  @override
  void dispose() {
    _dragResetController.dispose();
    _dragOffsetY.dispose();
    _lyricsAnimController.dispose();
    _isLyricsView.dispose();
    super.dispose();
  }

  void _resetDragPosition(double screenHeight) {
    final startOffset = _dragOffsetY.value;
    if (startOffset <= 0) {
      AudioPlayerTransition.dragProgress.value = 0.0;
      return;
    }
    _dragResetController.stop();
    _dragResetAnim = Tween<double>(begin: startOffset, end: 0.0).animate(
      CurvedAnimation(
        parent: _dragResetController,
        curve: Curves.easeOutCubic,
      ),
    )..addListener(() {
        final v = _dragResetAnim?.value ?? 0.0;
        _dragOffsetY.value = v;
        AudioPlayerTransition.dragProgress.value =
            (v / (screenHeight * 0.45)).clamp(0.0, 1.0);
      });
    _dragResetController.forward(from: 0.0);
  }

  void _openLyrics() {
    if (_lyricsAnimController.isAnimating) return;
    _isLyricsView.value = true;
    _lyricsAnimController.forward();
  }

  void _closeLyrics() {
    if (_lyricsAnimController.isAnimating) return;
    _lyricsAnimController.reverse().then((_) {
      if (mounted) {
        _isLyricsView.value = false;
      }
    });
  }

  void _showMoreOptions(
      BuildContext context, Songmodel songData, double screenSize,
      {GlobalKey? buttonKey}) {
    //  Find the button's position and size
    final keyToUse = buttonKey ?? _menuButtonKey;
    final RenderBox? renderBox =
        keyToUse.currentContext?.findRenderObject() as RenderBox?;

    final double screenHeight = MediaQuery.of(context).size.height;
    final double screenWidth = MediaQuery.of(context).size.width;

    // Configuration
    const double gap = 6.0; // Space between button and menu
    const double padding = 16.0; // Safe distance from screen edges
    const double menuWidth = 250.0;

    final double leftPosition;
    final double? bottomPos;
    final double? topPos;
    final double maxHeight;

    if (renderBox != null) {
      final Offset offset = renderBox.localToGlobal(Offset.zero);
      final Size buttonSize = renderBox.size;
      final bool showAbove = offset.dy > screenHeight / 2;
      double calcLeft = offset.dx + buttonSize.width - menuWidth;
      if (calcLeft + menuWidth > screenWidth - padding) {
        calcLeft = screenWidth - menuWidth - padding;
      } else if (calcLeft < padding) {
        calcLeft = padding;
      }
      leftPosition = calcLeft;
      bottomPos = showAbove ? (screenHeight - offset.dy) + gap : null;
      topPos = showAbove ? null : offset.dy + buttonSize.height + gap;
      maxHeight = showAbove
          ? offset.dy - (padding * 2)
          : screenHeight - (offset.dy + buttonSize.height) - (padding * 2);
    } else {
      leftPosition = screenWidth - menuWidth - padding;
      topPos = MediaQuery.paddingOf(context).top + 60;
      bottomPos = null;
      maxHeight = screenHeight - topPos - (padding * 2);
    }

    showModalBottomSheet(
      useRootNavigator: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.transparent,
      builder: (context) {
        return GestureDetector(
          // Tap outside to close
          onTap: () => context.pop(),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.transparent,
            child: Stack(
              children: [
                Positioned(
                  // Horizontal Alignment
                  left: leftPosition,
                  width: menuWidth,

                  // Vertical Alignment Logic:
                  bottom: bottomPos,
                  top: topPos,

                  child: ConstrainedBox(
                    // Responsive: Limit height so it doesn't go off-screen
                    constraints: BoxConstraints(
                      maxHeight: maxHeight,
                    ),
                    // Material wrapper ensures shadow and proper rendering
                    child: Material(
                      color: Colors.transparent,
                      child: SingleChildScrollView(
                        // Allows scrolling if the menu is too tall for the remaining screen space
                        child: SongOptionsMenu(
                          songData: songData,
                          screenSize: screenSize,
                          tabRouteENUM: TabRouteENUM.other,
                          menuType: SongMenuType.audioPlayer,
                          onTimerTap: () {
                            context.pop();
                            _showSleepTimerDialog(context); // Show timer
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Songmodel _getCurrentlyPlayingSong(BuildContext context) {
    final state = context.read<SongstreamBloc>().state;
    if (state is LoadingState) return state.songData;
    if (state is PlayingState) return state.songData;
    if (state is PausedState) return state.songData;
    return widget.routeData["songdata"] as Songmodel;
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;

    Songmodel songData = _getCurrentlyPlayingSong(context);
    final route = widget.routeData["route"] as SongMiniPlayerRoute;
    final songIndex = widget.routeData["songindex"] as int;

    final theme = Theme.of(context);
    final bottomActionColor = Colors.white.withValues(alpha: 0.65);

    final double k = (screenSize / 852).clamp(0.82, 1.12).toDouble();
    double sp(double v) => v * k;

    // Taller poster than before (more of the artwork is visible). It is capped
    // so the controls block always has enough room on short devices.
    final artHeight = math.min(screenWidth * 1.2, screenSize * 0.66);

    // The poster is full-bleed, so everything that sits on top of it
    // (text, default icons, sliders) should be white regardless of app theme.
    final foregroundTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        onSurface: Colors.white,
        onSurfaceVariant: Colors.white,
      ),
      iconTheme: theme.iconTheme.copyWith(color: Colors.white),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: Colors.white),
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_lyricsAnimController.isAnimating) return;
        if (_isLyricsView.value || _lyricsAnimController.value > 0) {
          _closeLyrics();
          return;
        }
        context.pop();
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: _isLyricsView,
        builder: (context, isLyrics, child) {
          // Poster is always dark-ish at the top/bottom -> light icons.
          final overlayStyle = isLyrics
              ? SystemUiOverlayStyle.light.copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.black,
                )
              : SystemUiOverlayStyle.light.copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: Brightness.light,
                  systemNavigationBarContrastEnforced: false,
                );
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: child!,
          );
        },
        child: MultiBlocListener(
          listeners: [
            BlocListener<DownloadManagerBloc, DownloadManagerState>(
              listenWhen: (previous, current) {
                for (final vId in current.tasks.keys) {
                  final prev = previous.task(vId);
                  final curr = current.task(vId);
                  if (curr?.status == DownloadTaskStatus.error &&
                      prev?.status != DownloadTaskStatus.error) {
                    return true;
                  }
                }
                return false;
              },
              listener: (context, state) {
                for (final task in state.tasks.values) {
                  if (task.status == DownloadTaskStatus.error) {
                    showSnackbar(
                        context, task.errorMessage ?? 'Download failed');
                  }
                }
              },
            ),
            BlocListener<SongstreamBloc, SongstreamState>(
              listenWhen: songChanged,
              listener: (context, state) {
                final id = songIdOf(state);
                if (id != null) {
                  context.read<FavoritesBloc>().add(IsFavoritesEvent(vId: id));
                }
                setState(() {});
              },
            ),
          ],
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: ValueListenableBuilder<bool>(
              valueListenable: _isLyricsView,
              builder: (context, isLyrics, child) {
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragStart: isLyrics
                      ? null
                      : (_) {
                          _dragResetController.stop();
                        },
                  onVerticalDragUpdate: isLyrics
                      ? null
                      : (details) {
                          final next = (_dragOffsetY.value + details.delta.dy)
                              .clamp(0.0, screenSize);
                          _dragOffsetY.value = next;
                          AudioPlayerTransition.dragProgress.value =
                              (next / (screenSize * 0.45)).clamp(0.0, 1.0);
                        },
                  onVerticalDragEnd: isLyrics
                      ? null
                      : (details) {
                          final velocity = details.primaryVelocity ?? 0.0;
                          if (!_isPopping &&
                              (_dragOffsetY.value > 95 || velocity > 500)) {
                            _isPopping = true;
                            context.pop();
                          } else {
                            _resetDragPosition(screenSize);
                          }
                        },
                  onVerticalDragCancel:
                      isLyrics ? null : () => _resetDragPosition(screenSize),
                  child: child!,
                );
              },
              child: ValueListenableBuilder<double>(
                valueListenable: _dragOffsetY,
                builder: (context, dy, playerBody) {
                  final progress = (dy / (screenSize * 0.45)).clamp(0.0, 1.0);
                  final scale = 1.0 - 0.04 * progress;
                  final radius = 28.0 * progress;
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.topCenter,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: playerBody,
                      ),
                    ),
                  );
                },
                child: SizedBox.expand(
                  child: ColoredBox(
                    color: theme.scaffoldBackgroundColor,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        BlocBuilder<SongstreamBloc, SongstreamState>(
                          buildWhen: songChanged,
                          builder: (context, state) {
                            final currentSongData = songFrom(state, songData);
                            final quality = HiveDataBaseSingleton
                                .instance.getData.thumbnailQuality;
                            final highResUrl = currentSongData.isLocal
                                ? currentSongData.thumbnail
                                : getHighResThumbnail(
                                    currentSongData.thumbnail,
                                    videoId: currentSongData.vId,
                                    quality: quality,
                                  );

                            return SizedBox.expand(
                              child: AudioPlayerPosterBackdrop(
                                artHeight: artHeight,
                                posterKey: ValueKey(currentSongData.vId),
                                imageBuilder: (w, h) => AudioPlayerPosterImage(
                                  imageUrl: highResUrl,
                                  fallbackUrl: currentSongData.thumbnail,
                                  width: w,
                                  height: h,
                                  isLocal: currentSongData.isLocal,
                                ),
                              ),
                            );
                          },
                        ),

                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 140,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.30),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // FROSTED GLASS BEHIND THE CONTROLS
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AudioPlayerFrostedBottomOverlay(
                            height: screenSize * 0.50,
                          ),
                        ),

                        Theme(
                          data: foregroundTheme,
                          child: SafeArea(
                            child: _SwipeUpDetector(
                              onSwipeUp: () =>
                                  _showUpcomingSongsBottomSheet(context),
                              child: Column(
                                children: [
                                  // SizedBox(height: screenSize * 0.01),
                                  //  Top Grab Handle
                                  Center(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => context.pop(),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 6.0, horizontal: 20.0),
                                        child: Container(
                                          width: 40,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.3),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const Spacer(),

                                  //  Title, Artist & Like Button
                                  Padding(
                                    padding: EdgeInsets.only(
                                        left: screenWidth * 0.075,
                                        right: screenWidth * 0.04),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              BlocBuilder<SongstreamBloc,
                                                  SongstreamState>(
                                                buildWhen: songChanged,
                                                builder: (context, state) {
                                                  final currentSongData =
                                                      songFrom(state, songData);
                                                  return animatedText(
                                                    text: currentSongData
                                                        .songName,
                                                    style: TextStyle(
                                                      fontFamily: 'Serif',
                                                      fontSize: 22,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurface,
                                                    ),
                                                  );
                                                },
                                              ),
                                              // Title -> artist
                                              SizedBox(height: sp(3)),
                                              BlocBuilder<SongstreamBloc,
                                                  SongstreamState>(
                                                buildWhen: songChanged,
                                                builder: (context, state) {
                                                  final currentSongData =
                                                      songFrom(state, songData);
                                                  return GestureDetector(
                                                    onTap: () {
                                                      navigateToArtistOrShowSheet(
                                                        context: context,
                                                        songData:
                                                            currentSongData,
                                                      );
                                                    },
                                                    child: animatedText(
                                                      text: currentSongData
                                                          .artist.name,
                                                      style: TextStyle(
                                                        fontSize: 19,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurface
                                                            .withValues(
                                                                alpha: 0.6),
                                                        fontWeight:
                                                            FontWeight.w400,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                        BlocBuilder<SongstreamBloc,
                                            SongstreamState>(
                                          buildWhen: (previous, current) =>
                                              previous != current,
                                          builder: (context, songState) {
                                            final currentSongData =
                                                songFrom(songState, songData);
                                            return BlocBuilder<FavoritesBloc,
                                                FavoritesState>(
                                              buildWhen: (previous, current) {
                                                // Rebuild when song changes or favorite state changes
                                                if (previous
                                                        is IsFavoritesState &&
                                                    current
                                                        is IsFavoritesState) {
                                                  return previous.vId !=
                                                          current.vId ||
                                                      previous.isFavorites !=
                                                          current.isFavorites;
                                                }
                                                return previous != current;
                                              },
                                              builder: (context, favState) {
                                                bool isFavorite = false;
                                                if (favState
                                                        is IsFavoritesState &&
                                                    favState.vId ==
                                                        currentSongData.vId) {
                                                  isFavorite =
                                                      favState.isFavorites;
                                                }
                                                return IconButton(
                                                  onPressed: () {
                                                    if (isFavorite) {
                                                      context
                                                          .read<FavoritesBloc>()
                                                          .add(RemoveFromFavoritesEvent(
                                                              vId:
                                                                  currentSongData
                                                                      .vId));
                                                    } else {
                                                      context
                                                          .read<FavoritesBloc>()
                                                          .add(AddToFavoritesEvent(
                                                              song:
                                                                  currentSongData));
                                                    }
                                                  },
                                                  icon: Icon(
                                                    isFavorite
                                                        ? CupertinoIcons
                                                            .heart_fill
                                                        : CupertinoIcons.heart,
                                                    color: isFavorite
                                                        ? Colors.red
                                                        : Theme.of(context)
                                                            .colorScheme
                                                            .onSurface
                                                            .withValues(
                                                                alpha: 0.6),
                                                    size: 28,
                                                  ),
                                                );
                                              },
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Artist -> progress bar
                                  SizedBox(height: sp(16)),

                                  // Progress bar + (bottom-centre) view-count
                                  // badge, where Apple Music shows "Dolby Atmos"
                                  // Stack(
                                  //   alignment: Alignment.bottomCenter,
                                  //   children: [
                                  StreamBuilderWidget(screenWidth: screenWidth),
                                  // Positioned(
                                  //   left: 0,
                                  //   right: 0,
                                  //   bottom: _viewBadgeBottomOffset,
                                  //   child: IgnorePointer(
                                  //     child: Row(
                                  //       mainAxisAlignment:
                                  //           MainAxisAlignment.center,
                                  //       children: [
                                  //         BlocBuilder<SongstreamBloc,
                                  //             SongstreamState>(
                                  //           buildWhen: songChanged,
                                  //           builder: (context, state) {
                                  //             final label = viewCountLabel(
                                  //                 songFrom(state, songData));
                                  //             return AnimatedSwitcher(
                                  //               duration: const Duration(
                                  //                   milliseconds: 250),
                                  //               child: label == null
                                  //                   ? const SizedBox.shrink()
                                  //                   : AudioPlayerViewCountBadge(
                                  //                       key: ValueKey(label),
                                  //                       label: label,
                                  //                     ),
                                  //             );
                                  //           },
                                  //         ),
                                  //       ],
                                  //     ),
                                  //   ),
                                  //     // ),
                                  //   ],
                                  // ),

                                  // Time labels -> transport controls
                                  // SizedBox(height: sp(10)),

                                  // Controls (Prev, Play, Next)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: screenWidth * 0.13),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        IconButton(
                                          iconSize: 40,
                                          onPressed: () {
                                            context
                                                .read<SongstreamBloc>()
                                                .add(PlayPreviousSongEvent());
                                          },
                                          icon: const Icon(
                                              CupertinoIcons.backward_fill),
                                        ),
                                        BlocBuilder<SongstreamBloc,
                                            SongstreamState>(
                                          buildWhen: songChanged,
                                          builder: (context, state) {
                                            final currentSongData =
                                                songFrom(state, songData);
                                            return SizedBox(
                                              height: 80,
                                              width: 80,
                                              child: FittedBox(
                                                fit: BoxFit.fill,
                                                child: Player(
                                                  songData: currentSongData,
                                                  songIndex: songIndex,
                                                  screenSize: screenSize,
                                                  route: route,
                                                  isPlaylist: widget.routeData[
                                                          "isplaylist"] ??
                                                      false,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        IconButton(
                                          iconSize: 40,
                                          onPressed: () {
                                            context
                                                .read<SongstreamBloc>()
                                                .add(PlayNextSongEvent());
                                          },
                                          icon: const Icon(
                                              CupertinoIcons.forward_fill),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Controls -> volume slider
                                  SizedBox(height: sp(22)),

                                  // Volume Slider
                                  VolumeSlider(screenWidth: screenWidth),

                                  // Volume -> bottom actions
                                  SizedBox(height: sp(18)),

                                  // Bottom Actions
                                  Padding(
                                    padding: EdgeInsets.only(
                                        left: screenWidth * 0.12,
                                        right: screenWidth * 0.12),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        BlocBuilder<SongstreamBloc,
                                            SongstreamState>(
                                          builder: (context, songStreamState) {
                                            final activeSong = songFrom(
                                                songStreamState, songData);
                                            return IconButton(
                                              onPressed: () {
                                                navigateToArtistOrShowSheet(
                                                  context: context,
                                                  songData: activeSong,
                                                );
                                              },
                                              icon: Icon(
                                                CupertinoIcons
                                                    .person_crop_circle_fill,
                                                color: bottomActionColor,
                                                size: 28.5,
                                              ),
                                            );
                                          },
                                        ),
                                        IconButton(
                                          onPressed: _openLyrics,
                                          icon: Icon(
                                            Icons.lyrics_outlined,
                                            color: bottomActionColor,
                                            size: 28.5,
                                          ),
                                        ),
                                        BlocBuilder<SongstreamBloc,
                                            SongstreamState>(
                                          buildWhen: (previous, current) =>
                                              previous != current,
                                          builder: (context, state) {
                                            return IconButton(
                                              onPressed: () {
                                                context
                                                    .read<SongstreamBloc>()
                                                    .add(LoopEvent());
                                              },
                                              icon: FaIcon(
                                                context
                                                        .read<SongstreamBloc>()
                                                        .getLoopStatus
                                                    ? FontAwesomeIcons.repeat
                                                    : FontAwesomeIcons.shuffle,
                                                color: bottomActionColor,
                                                size: 23,
                                              ),
                                            );
                                          },
                                        ),
                                        // Download button with progress indicator
                                        //  Wrap the Menu/Download button in a Container with the GlobalKey
                                        Container(
                                          key: _menuButtonKey,
                                          child: BlocBuilder<SongstreamBloc,
                                              SongstreamState>(
                                            buildWhen: (previous, current) =>
                                                previous != current,
                                            builder: (context, songState) {
                                              final currentSongData =
                                                  songFrom(songState, songData);
                                              return BlocBuilder<
                                                  DownloadManagerBloc,
                                                  DownloadManagerState>(
                                                buildWhen: (prev, curr) =>
                                                    prev.task(
                                                        currentSongData.vId) !=
                                                    curr.task(
                                                        currentSongData.vId),
                                                builder: (context, state) {
                                                  final task = state.task(
                                                      currentSongData.vId);
                                                  final isDownloading =
                                                      task != null &&
                                                          task.status ==
                                                              DownloadTaskStatus
                                                                  .downloading;
                                                  final progress =
                                                      task?.progress ?? 0.0;

                                                  if (isDownloading) {
                                                    return GestureDetector(
                                                      onTap: () =>
                                                          _showMoreOptions(
                                                              context,
                                                              currentSongData,
                                                              screenSize),
                                                      child: SizedBox(
                                                        width: 32,
                                                        height: 32,
                                                        child: Stack(
                                                          alignment:
                                                              Alignment.center,
                                                          children: [
                                                            // Circular progress indicator
                                                            CircularProgressIndicator(
                                                              value: progress /
                                                                  100,
                                                              strokeWidth: 3,
                                                              backgroundColor: Theme
                                                                      .of(
                                                                          context)
                                                                  .colorScheme
                                                                  .onSurface
                                                                  .withValues(
                                                                      alpha:
                                                                          0.1),
                                                              valueColor:
                                                                  AlwaysStoppedAnimation<
                                                                      Color>(
                                                                bottomActionColor,
                                                              ),
                                                            ),
                                                            // Cloud download icon
                                                            Icon(
                                                              CupertinoIcons
                                                                  .cloud_download,
                                                              color:
                                                                  bottomActionColor,
                                                              size: 16,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    );
                                                  } else {
                                                    return IconButton(
                                                      onPressed: () =>
                                                          _showMoreOptions(
                                                              context,
                                                              currentSongData,
                                                              screenSize),
                                                      icon: FaIcon(
                                                        FontAwesomeIcons.list,
                                                        color:
                                                            bottomActionColor,
                                                        size: 24,
                                                      ),
                                                    );
                                                  }
                                                },
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Swipe-up handle for the queue (kept tight to
                                  // the bottom so the whole block sits lower)
                                  Center(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () =>
                                          _showUpcomingSongsBottomSheet(
                                              context),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 6.0, horizontal: 40.0),
                                        child: Container(
                                          width: 40,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.3),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Sleep Timer Indicator (moved from the old album art
                        // card to the top of the poster)
                        Positioned(
                          top: MediaQuery.paddingOf(context).top + 28,
                          left: 0,
                          right: 0,
                          child: const Center(
                            child: SleepTimerIndicator(),
                          ),
                        ),

                        // Animated Lyrics Page (Slides in from bottom to top, out top to bottom)
                        AnimatedBuilder(
                          animation: _lyricsAnimController,
                          builder: (context, child) {
                            if (_lyricsAnimController.value == 0 &&
                                !_lyricsAnimController.isAnimating &&
                                !_isLyricsView.value) {
                              return const SizedBox.shrink();
                            }
                            return SlideTransition(
                              position: _lyricsSlideAnimation,
                              child: ClipRect(
                                child: child!,
                              ),
                            );
                          },
                          child: MusicLyricsView(
                            songData: songData,
                            screenSize: screenSize,
                            screenWidth: screenWidth,
                            songIndex: songIndex,
                            route: route,
                            isPlaylist: widget.routeData["isplaylist"] ?? false,
                            isLyricsVisible: _isLyricsView,
                            onCloseLyrics: _closeLyrics,
                            onOpenQueue: () =>
                                _showUpcomingSongsBottomSheet(context),
                            onShowOptions: (menuKey) => _showMoreOptions(
                              context,
                              songData,
                              screenSize,
                              buttonKey: menuKey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showSleepTimerDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.transparent,
      builder: (context) {
        return GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.transparent,
            child: const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 30),
                child: SleepTimerWidget(),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showUpcomingSongsBottomSheet(BuildContext context) {
    if (_isUpcomingSheetOpen) return;
    _isUpcomingSheetOpen = true;

    showModalBottomSheet(
      useRootNavigator: true,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: Colors.transparent,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: GestureDetector(
                onTap:
                    () {}, // Prevent tap from closing when tapping on the sheet
                child: const UpcomingSongsBottomSheet(),
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      _isUpcomingSheetOpen = false;
    });
  }
}
