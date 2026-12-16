import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:nex_music/bloc/download_manager_bloc/bloc/download_manager_bloc.dart';
import 'package:nex_music/model/download_task_model.dart';
import 'package:nex_music/bloc/favorites_bloc/bloc/favorites_bloc.dart';
import 'package:nex_music/bloc/sleep_timer_bloc/bloc/sleep_timer_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/bloc/upnext_bloc/upnext_bloc.dart';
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
import 'package:nex_music/presentation/audio_player/widget/up_next_spring_sheet.dart';

class AudioPlayerScreen extends StatefulWidget {
  static const routeName = "/audioplayer";
  final Map<String, dynamic> routeData;
  const AudioPlayerScreen({super.key, required this.routeData});

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

enum _PlayerVerticalDragMode {
  none,
  dismissPlayer,
  queueSheet,
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen>
    with TickerProviderStateMixin {
  static const double _queueMinExtent = 0.0;
  static const SpringDescription _queueSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 34.0,
  );
  static const Tolerance _queueSpringTolerance = Tolerance(
    distance: 0.0008,
    velocity: 0.003,
  );

  late final DraggableScrollableController _queueSheetController;
  late final AnimationController _queueSpringController;
  final ValueNotifier<double> _queueProgress = ValueNotifier<double>(0.0);

  double _currentScreenH = 800.0;
  double _currentQueueMaxExtent = 0.86;
  _PlayerVerticalDragMode _verticalDragMode = _PlayerVerticalDragMode.none;
  DragStartDetails? _pendingDragStart;
  VelocityTracker? _sheetPointerTracker;
  int? _sheetActivePointer;
  //  Add a GlobalKey to track the position of the menu button
  final GlobalKey _menuButtonKey = GlobalKey();
  final ValueNotifier<bool> _isLyricsView = ValueNotifier<bool>(false);
  late final AnimationController _lyricsAnimController;
  late final Animation<Offset> _lyricsSlideAnimation;

  // static const double _viewBadgeBottomOffset = 0;

  @override
  void initState() {
    _lyricsAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 230),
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

    AudioPlayerSheetController.instance.onBackOverride = _handleBackOverride;
    _queueSheetController = DraggableScrollableController();
    _queueSpringController = AnimationController.unbounded(
      vsync: this,
      value: _queueMinExtent,
    )..addListener(_syncQueueSheetToSpring);
    UpNextSheetController.instance.attach(
      closeCallback: _closeQueue,
      progressListenable: _queueProgress,
    );

    context.read<UserPlaylistBloc>().add(GetUserPlaylistsEvent());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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

  void _syncQueueSheetToSpring() {
    final double clamped = _queueSpringController.value
        .clamp(_queueMinExtent, _currentQueueMaxExtent);
    final double range = _currentQueueMaxExtent - _queueMinExtent;
    if (range > 0) {
      _queueProgress.value =
          ((clamped - _queueMinExtent) / range).clamp(0.0, 1.0);
    }
    if (_queueSheetController.isAttached &&
        (clamped - _queueSheetController.size).abs() > 0.0001) {
      _queueSheetController.jumpTo(clamped);
    }
  }

  void _queueSpringTo(double target, {double velocityPixelsPerSecond = 0.0}) {
    final double current = _queueSheetController.isAttached
        ? _queueSheetController.size
        : _queueSpringController.value;
    final double start = current.clamp(_queueMinExtent, _currentQueueMaxExtent);
    final double clampedTarget =
        target.clamp(_queueMinExtent, _currentQueueMaxExtent);

    _queueSpringController.stop();
    _queueSpringController.value = start;
    final double normalizedVelocity = _currentScreenH > 0
        ? (-velocityPixelsPerSecond / _currentScreenH).clamp(-4.0, 4.0)
        : 0.0;

    _queueSpringController.animateWith(
      SpringSimulation(
        _queueSpring,
        start,
        clampedTarget,
        normalizedVelocity,
        tolerance: _queueSpringTolerance,
      ),
    );
  }

  void _openQueue(BuildContext context) {
    if (!mounted) return;
    context.read<UpnextBloc>().add(LoadUpcomingSongsEvent());
    _queueSpringTo(_currentQueueMaxExtent);
  }

  void _closeQueue() {
    if (!mounted) return;
    _queueSpringTo(_queueMinExtent);
  }

  void _queueDragStart(DragStartDetails details) {
    _queueSpringController.stop();
    if (_queueProgress.value <= 0.02 && mounted) {
      context.read<UpnextBloc>().add(LoadUpcomingSongsEvent());
    }
    if (_queueSheetController.isAttached) {
      _queueSpringController.value = _queueSheetController.size;
    }
  }

  void _queueDragUpdate(DragUpdateDetails details) {
    if (_currentScreenH <= 0) return;
    final double current = _queueSheetController.isAttached
        ? _queueSheetController.size
        : _queueSpringController.value;
    final double next = (current - details.delta.dy / _currentScreenH)
        .clamp(_queueMinExtent, _currentQueueMaxExtent);
    _queueSpringController.value = next;
    if (_queueSheetController.isAttached) {
      _queueSheetController.jumpTo(next);
    }
    final double range = _currentQueueMaxExtent - _queueMinExtent;
    if (range > 0) {
      _queueProgress.value =
          ((next - _queueMinExtent) / range).clamp(0.0, 1.0);
    }
  }

  void _queueDragEnd(DragEndDetails details) {
    _finishQueueDragWithVelocity(details.primaryVelocity ?? 0.0);
  }

  void _finishQueueDragWithVelocity(double velocityY) {
    final double current = _queueSheetController.isAttached
        ? _queueSheetController.size
        : _queueSpringController.value;
    final double midpoint = (_queueMinExtent + _currentQueueMaxExtent) * 0.5;

    if (velocityY < -520) {
      _queueSpringTo(_currentQueueMaxExtent,
          velocityPixelsPerSecond: velocityY);
    } else if (velocityY > 520) {
      _queueSpringTo(_queueMinExtent, velocityPixelsPerSecond: velocityY);
    } else {
      _queueSpringTo(
        current >= midpoint ? _currentQueueMaxExtent : _queueMinExtent,
        velocityPixelsPerSecond: velocityY,
      );
    }
  }

  void _handlePlayerDragStart(DragStartDetails details) {
    if (_queueProgress.value > 0.01) {
      _verticalDragMode = _PlayerVerticalDragMode.queueSheet;
      _queueDragStart(details);
      return;
    }
    _verticalDragMode = _PlayerVerticalDragMode.none;
    _pendingDragStart = details;
  }

  void _handlePlayerDragUpdate(DragUpdateDetails details, double dragTravel) {
    if (_verticalDragMode == _PlayerVerticalDragMode.none &&
        _pendingDragStart != null) {
      final double totalDy =
          details.globalPosition.dy - _pendingDragStart!.globalPosition.dy;
      if (totalDy < -2.0 || details.delta.dy < -1.0) {
        _verticalDragMode = _PlayerVerticalDragMode.queueSheet;
        _queueDragStart(_pendingDragStart!);
        _queueDragUpdate(details);
        return;
      } else if (totalDy > 2.0 || details.delta.dy > 1.0) {
        _verticalDragMode = _PlayerVerticalDragMode.dismissPlayer;
        AudioPlayerSheetController.instance
            .startDrag(_pendingDragStart!, dragTravel);
        AudioPlayerSheetController.instance.updateDrag(details);
        return;
      }
      return;
    }

    if (_verticalDragMode == _PlayerVerticalDragMode.dismissPlayer) {
      AudioPlayerSheetController.instance.updateDrag(details);
    } else if (_verticalDragMode == _PlayerVerticalDragMode.queueSheet) {
      _queueDragUpdate(details);
    }
  }

  void _handlePlayerDragEnd(DragEndDetails details) {
    if (_verticalDragMode == _PlayerVerticalDragMode.dismissPlayer) {
      AudioPlayerSheetController.instance.endDrag(details);
    } else if (_verticalDragMode == _PlayerVerticalDragMode.queueSheet) {
      _queueDragEnd(details);
    }
    _verticalDragMode = _PlayerVerticalDragMode.none;
    _pendingDragStart = null;
  }

  void _handlePlayerDragCancel() {
    if (_verticalDragMode == _PlayerVerticalDragMode.dismissPlayer) {
      AudioPlayerSheetController.instance.endDrag(DragEndDetails());
    } else if (_verticalDragMode == _PlayerVerticalDragMode.queueSheet) {
      _queueDragEnd(DragEndDetails());
    }
    _verticalDragMode = _PlayerVerticalDragMode.none;
    _pendingDragStart = null;
  }

  bool _handleBackOverride() {
    if (_queueProgress.value > 0.05 ||
        (_queueSpringController.isAnimating && _queueProgress.value > 0.02)) {
      _closeQueue();
      return true;
    }
    if (_lyricsAnimController.isAnimating) return true;
    if (_isLyricsView.value || _lyricsAnimController.value > 0) {
      _closeLyrics();
      return true;
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant AudioPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSong = oldWidget.routeData['songdata'] as Songmodel?;
    final newSong = widget.routeData['songdata'] as Songmodel?;
    if (oldSong?.vId != newSong?.vId && newSong != null) {
      context.read<FavoritesBloc>().add(IsFavoritesEvent(vId: newSong.vId));
      if (_isLyricsView.value || _lyricsAnimController.value > 0) {
        _closeLyrics();
      }
    }
  }

  @override
  void dispose() {
    if (AudioPlayerSheetController.instance.onBackOverride ==
        _handleBackOverride) {
      AudioPlayerSheetController.instance.onBackOverride = null;
    }
    UpNextSheetController.instance.detach(_closeQueue);
    _queueSheetController.dispose();
    _queueSpringController.dispose();
    _queueProgress.dispose();
    _lyricsAnimController.dispose();
    _isLyricsView.dispose();
    super.dispose();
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
    final theme = Theme.of(context);
    final menuTheme = theme.brightness == Brightness.light
        ? theme.copyWith(
            iconTheme: theme.iconTheme.copyWith(color: Colors.black87),
          )
        : theme;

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
      useRootNavigator: false,
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      barrierColor: Colors.transparent,
      builder: (context) {
        return GestureDetector(
          // Tap outside to close
          onTap: () => Navigator.of(context).pop(),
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
                    child: Theme(
                      data: menuTheme,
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
                              Navigator.of(context).pop();
                              _showSleepTimerDialog(context); // Show timer
                            },
                          ),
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
    final topPad = MediaQuery.paddingOf(context).top;
    _currentScreenH = screenSize;
    _currentQueueMaxExtent = ((screenSize -
                (topPad + UpNextMiniHeaderBar.headerHeight)) /
            screenSize)
        .clamp(0.72, 0.94);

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
        AudioPlayerSheetController.instance.closePlayer();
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
                final dragTravel = math.max(1.0, screenSize - 120.0);
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragStart:
                      isLyrics ? null : _handlePlayerDragStart,
                  onVerticalDragUpdate: isLyrics
                      ? null
                      : (details) =>
                          _handlePlayerDragUpdate(details, dragTravel),
                  onVerticalDragEnd: isLyrics ? null : _handlePlayerDragEnd,
                  onVerticalDragCancel:
                      isLyrics ? null : _handlePlayerDragCancel,
                  child: child!,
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
                              queueProgress: _queueProgress,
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

                      // Subtle dark scrim behind the top MiniPlayer header as queue opens
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: topPad + UpNextMiniHeaderBar.headerHeight,
                        child: IgnorePointer(
                          child: ValueListenableBuilder<double>(
                            valueListenable: _queueProgress,
                            builder: (context, p, _) {
                              if (p <= 0.001) return const SizedBox.shrink();
                              return ColoredBox(
                                color: Colors.black.withValues(alpha: 0.28 * p),
                              );
                            },
                          ),
                        ),
                      ),

                      // FROSTED GLASS BEHIND THE CONTROLS
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: AnimatedBuilder(
                          animation: Listenable.merge(
                              [_queueProgress, _lyricsAnimController]),
                          builder: (context, child) {
                            final lyricsSettled =
                                _lyricsAnimController.value >= 1.0 &&
                                    !_lyricsAnimController.isAnimating;
                            if (lyricsSettled) {
                              return const SizedBox.shrink();
                            }
                            final p = _queueProgress.value;
                            return Opacity(
                              opacity: (1.0 - p * 1.15).clamp(0.0, 1.0),
                              child: child,
                            );
                          },
                          child: AudioPlayerFrostedBottomOverlay(
                            height: screenSize * 0.50,
                          ),
                        ),
                      ),

                      Theme(
                        data: foregroundTheme,
                        child: SafeArea(
                          child: AnimatedBuilder(
                            animation: Listenable.merge(
                                [_queueProgress, _lyricsAnimController]),
                            builder: (context, child) {
                              final p = _queueProgress.value;
                              final lyricsSettled =
                                  _lyricsAnimController.value >= 1.0 &&
                                      !_lyricsAnimController.isAnimating;
                              return Visibility(
                                visible: !lyricsSettled,
                                maintainState: true,
                                child: IgnorePointer(
                                  ignoring: p > 0.08,
                                  child: Opacity(
                                    opacity: (1.0 - p * 1.15).clamp(0.0, 1.0),
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: Column(
                              children: [
                                // SizedBox(height: screenSize * 0.01),
                                //  Top Grab Handle
                                Center(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => AudioPlayerSheetController
                                        .instance
                                        .closePlayer(),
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
                                                  text:
                                                      currentSongData.songName,
                                                  style: TextStyle(
                                                    fontFamily: 'Serif',
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.bold,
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
                                                      songData: currentSongData,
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
                                                  current is IsFavoritesState) {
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
                                                            vId: currentSongData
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
                                                final task = state
                                                    .task(currentSongData.vId);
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
                                                            value:
                                                                progress / 100,
                                                            strokeWidth: 3,
                                                            backgroundColor:
                                                                Theme.of(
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
                                                      color: bottomActionColor,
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
                                    onTap: () => _openQueue(context),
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
                        child: ValueListenableBuilder<double>(
                          valueListenable: _queueProgress,
                          builder: (context, p, child) {
                            return IgnorePointer(
                              ignoring: p > 0.08,
                              child: Opacity(
                                opacity: (1.0 - p * 1.15).clamp(0.0, 1.0),
                                child: child,
                              ),
                            );
                          },
                          child: const Center(
                            child: SleepTimerIndicator(),
                          ),
                        ),
                      ),

                      // Animated Lyrics Page (Slides in from bottom to top, out top to bottom)
                      ValueListenableBuilder<double>(
                        valueListenable: _queueProgress,
                        builder: (context, p, child) {
                          return IgnorePointer(
                            ignoring: p > 0.08,
                            child: Opacity(
                              opacity: (1.0 - p * 1.15).clamp(0.0, 1.0),
                              child: child,
                            ),
                          );
                        },
                        child: AnimatedBuilder(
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
                          child: RepaintBoundary(
                            child: MusicLyricsView(
                            songData: songData,
                            screenSize: screenSize,
                            screenWidth: screenWidth,
                            songIndex: songIndex,
                            route: route,
                            isPlaylist: widget.routeData["isplaylist"] ?? false,
                            isLyricsVisible: _isLyricsView,
                            onCloseLyrics: _closeLyrics,
                            onOpenQueue: () => _openQueue(context),
                            onQueueDragStart: _queueDragStart,
                            onQueueDragUpdate: _queueDragUpdate,
                            onQueueDragEnd: _queueDragEnd,
                            onShowOptions: (menuKey) => _showMoreOptions(
                              context,
                              songData,
                              screenSize,
                              buttonKey: menuKey,
                            ),
                          ),
                          ),
                        ),
                      ),

                      // Spring-driven Up Next queue sheet overlay
                      NotificationListener<DraggableScrollableNotification>(
                        onNotification: (notification) {
                          final double range =
                              _currentQueueMaxExtent - _queueMinExtent;
                          if (range > 0) {
                            _queueProgress.value =
                                ((notification.extent - _queueMinExtent) /
                                        range)
                                    .clamp(0.0, 1.0);
                          }
                          return false;
                        },
                        child: Listener(
                          behavior: HitTestBehavior.translucent,
                          onPointerDown: (event) {
                            _sheetActivePointer = event.pointer;
                            _sheetPointerTracker =
                                VelocityTracker.withKind(event.kind);
                            _sheetPointerTracker?.addPosition(
                                event.timeStamp, event.position);
                          },
                          onPointerMove: (event) {
                            if (_sheetActivePointer == event.pointer) {
                              _sheetPointerTracker?.addPosition(
                                  event.timeStamp, event.position);
                            }
                          },
                          onPointerUp: (event) {
                            if (_sheetActivePointer == event.pointer) {
                              final velY = _sheetPointerTracker
                                      ?.getVelocity()
                                      .pixelsPerSecond
                                      .dy ??
                                  0.0;
                              _sheetActivePointer = null;
                              _sheetPointerTracker = null;
                              if (_queueSheetController.isAttached &&
                                  !_queueSpringController.isAnimating) {
                                final size = _queueSheetController.size;
                                if (size > _queueMinExtent + 0.002 &&
                                    size < _currentQueueMaxExtent - 0.004) {
                                  _finishQueueDragWithVelocity(velY);
                                }
                              }
                            }
                          },
                          onPointerCancel: (event) {
                            if (_sheetActivePointer == event.pointer) {
                              _sheetActivePointer = null;
                              _sheetPointerTracker = null;
                            }
                          },
                          child: ValueListenableBuilder<double>(
                            valueListenable: _queueProgress,
                            builder: (context, p, child) {
                              return IgnorePointer(
                                ignoring: p <= 0.005,
                                child: Opacity(
                                  opacity: p > 0.002 ? 1.0 : 0.0,
                                  child: child,
                                ),
                              );
                            },
                            child: DraggableScrollableSheet(
                              controller: _queueSheetController,
                              initialChildSize: _queueMinExtent,
                              minChildSize: _queueMinExtent,
                              maxChildSize: _currentQueueMaxExtent,
                              snap: false,
                              builder: (sheetCtx, scrollController) {
                                return UpcomingSongsBottomSheet(
                                  scrollController: scrollController,
                                  onClose: _closeQueue,
                                  onHeaderDragStart: _queueDragStart,
                                  onHeaderDragUpdate: _queueDragUpdate,
                                  onHeaderDragEnd: _queueDragEnd,
                                );
                              },
                            ),
                          ),
                        ),
                      ),

                      // Compact MiniPlayer header revealed at the top when queue opens
                      UpNextMiniHeaderBar(
                        progressListenable: _queueProgress,
                        fallbackSong: songData,
                        onClose: _closeQueue,
                        onDragStart: _queueDragStart,
                        onDragUpdate: _queueDragUpdate,
                        onDragEnd: _queueDragEnd,
                      ),

                      // Morphed album art transitioning smoothly into the top MiniPlayer slot
                      UpNextMorphedArtwork(
                        progressListenable: _queueProgress,
                        isLyricsViewListenable: _isLyricsView,
                        fallbackSong: songData,
                        screenW: screenWidth,
                        screenH: screenSize,
                        startPosterHeight: artHeight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // );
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

}
