import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/core/route/go_router/go_router.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/core/theme/app_colors.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/enum/song_miniplayer_route.dart';
import 'package:nex_music/helper_function/audio_player/audio_player_helpers.dart';
import 'package:nex_music/helper_function/general/thumbnail.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/audio_player/screen/audio_player.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_visuals.dart';
import 'package:nex_music/presentation/audio_player/widget/miniplayer.dart';

class _MiniPlayerRegistration {
  final GlobalKey barKey;
  final GlobalKey artworkKey;
  final bool hasBottomNavBelow;

  const _MiniPlayerRegistration({
    required this.barKey,
    required this.artworkKey,
    required this.hasBottomNavBelow,
  });
}

/// Coordinates the persistent Apple Music / YouTube Music style spring-driven
/// sheet transition between [MiniPlayer] and [AudioPlayerScreen].
class AudioPlayerSheetController {
  AudioPlayerSheetController._();

  static final AudioPlayerSheetController instance =
      AudioPlayerSheetController._();

  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 430,
    damping: 39,
  );

  static const SpringDescription _closeSpring = SpringDescription(
    mass: 1,
    stiffness: 260,
    damping: 31,
  );

  final ValueNotifier<bool> isSheetActive = ValueNotifier<bool>(false);

  final ValueNotifier<bool> showSharpPosterInBody = ValueNotifier<bool>(true);

  final ValueNotifier<Map<String, dynamic>?> activeRouteData =
      ValueNotifier<Map<String, dynamic>?>(null);

  bool Function()? onBackOverride;

  OverlayState? _attachedOverlay;
  OverlayEntry? _overlayEntry;
  _AudioPlayerSheetHostState? _hostState;

  final List<_MiniPlayerRegistration> _miniPlayers = [];

  Rect? _miniArtRect;
  double? _collapsedTop;
  double? _collapsedBottom;

  double _dragStartProgress = 0.0;
  double _dragStartY = 0.0;
  double _dragTravel = 1.0;
  bool _pendingExpand = false;

  bool get isExpanded => (_hostState?.controller.value ?? 0.0) > 0.001;

  bool get isSettledOpen => (_hostState?.controller.value ?? 0.0) > 0.90;

  void registerMiniPlayer({
    required GlobalKey barKey,
    required GlobalKey artworkKey,
    required bool hasBottomNavBelow,
  }) {
    _miniPlayers.removeWhere((e) => e.barKey == barKey);
    _miniPlayers.add(_MiniPlayerRegistration(
      barKey: barKey,
      artworkKey: artworkKey,
      hasBottomNavBelow: hasBottomNavBelow,
    ));
    attachToRootOverlay();
  }

  void unregisterMiniPlayer(GlobalKey barKey) {
    _miniPlayers.removeWhere((e) => e.barKey == barKey);
  }

  void attachToRootOverlay() {
    final overlay = rootNavigatorKey.currentState?.overlay;
    if (overlay == null) return;
    if (_attachedOverlay == overlay && _overlayEntry != null) return;

    _overlayEntry?.remove();
    _overlayEntry = OverlayEntry(
      builder: (context) => _AudioPlayerSheetHost(
        onCreated: (state) {
          _hostState = state;
          if (_pendingExpand) {
            _pendingExpand = false;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              settleTo(true);
            });
          }
        },
        onDisposed: (state) {
          if (_hostState == state) {
            _hostState = null;
          }
        },
      ),
    );
    _attachedOverlay = overlay;
    overlay.insert(_overlayEntry!);
  }

  void _captureMiniPlayerGeometry(BuildContext? fallbackContext) {
    // Prefer the most recently mounted MiniPlayer whose RenderBox is currently painted.
    for (int i = _miniPlayers.length - 1; i >= 0; i--) {
      final reg = _miniPlayers[i];
      final barBox =
          reg.barKey.currentContext?.findRenderObject() as RenderBox?;
      final artBox =
          reg.artworkKey.currentContext?.findRenderObject() as RenderBox?;
      if (barBox != null && barBox.attached && barBox.hasSize) {
        final barPos = barBox.localToGlobal(Offset.zero);
        final media = MediaQuery.maybeOf(reg.barKey.currentContext!);
        final screenHeight = media?.size.height ?? 0.0;
        _collapsedTop = barPos.dy;
        _collapsedBottom = math.max(
          0.0,
          screenHeight - (barPos.dy + barBox.size.height),
        );
        if (artBox != null && artBox.attached && artBox.hasSize) {
          final artPos = artBox.localToGlobal(Offset.zero);
          _miniArtRect = artPos & artBox.size;
        } else {
          _miniArtRect = Rect.fromLTWH(16.0, barPos.dy + 8.0, 48.0, 48.0);
        }
        return;
      }
    }

    // Fallback geometry when opened directly from a song tile before MiniPlayer renders.
    final ctx = fallbackContext ?? rootNavigatorKey.currentContext;
    if (ctx != null) {
      final media = MediaQuery.of(ctx);
      final screenHeight = media.size.height;
      final bottomPad = media.padding.bottom;
      const miniHeight = 64.0;
      const approxNavHeight = 58.0;
      final bottomOffset = bottomPad + approxNavHeight;
      final top = math.max(0.0, screenHeight - miniHeight - bottomOffset);
      _collapsedTop = top;
      _collapsedBottom = bottomOffset;
      _miniArtRect = Rect.fromLTWH(16.0, top + 8.0, 48.0, 48.0);
    }
  }

  void openPlayer({
    required Map<String, dynamic> routeData,
    BuildContext? context,
  }) {
    attachToRootOverlay();
    _captureMiniPlayerGeometry(context);
    activeRouteData.value = routeData;

    if (_hostState == null) {
      _pendingExpand = true;
      return;
    }
    settleTo(true);
  }

  void closePlayer() {
    settleTo(false, spring: _closeSpring);
  }

  void collapseImmediately() {
    _pendingExpand = false;
    final playerNav = _hostState?._playerNavigatorKey.currentState;
    if (playerNav != null) {
      while (playerNav.canPop()) {
        playerNav.pop();
      }
    }
    final c = _hostState?.controller;
    if (c != null && c.value > 0.0) {
      c.stop();
      c.value = 0.0;
    }
  }

  void startDragFromMiniPlayer(
    DragStartDetails details, {
    required BuildContext context,
    required Songmodel songData,
    required int songIndex,
    required ThumbnailQuality quality,
  }) {
    attachToRootOverlay();
    _captureMiniPlayerGeometry(context);
    activeRouteData.value = {
      'songindex': songIndex,
      'songdata': songData,
      'route': SongMiniPlayerRoute.miniPlayerRoute,
      'quality': quality,
    };

    final screenHeight = MediaQuery.of(context).size.height;
    final travel = _collapsedTop ?? (screenHeight - 120.0);
    startDrag(details, travel);
  }

  void startDrag(DragStartDetails details, double travel) {
    final c = _hostState?.controller;
    if (c == null) return;
    c.stop();
    _dragStartProgress = c.value;
    _dragStartY = details.globalPosition.dy;
    _dragTravel = math.max(1.0, travel).toDouble();
  }

  void updateDrag(DragUpdateDetails details) {
    final c = _hostState?.controller;
    if (c == null) return;
    final dy = details.globalPosition.dy - _dragStartY;
    final next =
        (_dragStartProgress - dy / _dragTravel).clamp(0.0, 1.0).toDouble();
    c.value = next;
  }

  void endDrag(DragEndDetails details) {
    final c = _hostState?.controller;
    if (c == null) return;
    final velocityY = details.primaryVelocity ?? 0.0;
    final current = c.value;
    final bool expand;
    if (velocityY < -420) {
      expand = true;
    } else if (velocityY > 420) {
      expand = false;
    } else {
      expand = current >= 0.46;
    }
    settleTo(expand, velocityY: velocityY);
  }

  void settleTo(
    bool expanded, {
    double velocityY = 0.0,
    SpringDescription spring = _spring,
  }) {
    final c = _hostState?.controller;
    if (c == null) return;
    final target = expanded ? 1.0 : 0.0;
    if ((c.value - target).abs() < 0.001) {
      c.value = target;
      return;
    }
    final normalizedVelocity =
        (-velocityY / _dragTravel).clamp(-5.0, 5.0).toDouble();
    c.animateWith(
      SpringSimulation(spring, c.value, target, normalizedVelocity),
    );
  }
}

class AudioPlayerNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute && AudioPlayerSheetController.instance.isExpanded) {
      AudioPlayerSheetController.instance.collapseImmediately();
    }
    super.didPush(route, previousRoute);
  }
}

class _AudioPlayerSheetHost extends StatefulWidget {
  final ValueChanged<_AudioPlayerSheetHostState> onCreated;
  final ValueChanged<_AudioPlayerSheetHostState> onDisposed;

  const _AudioPlayerSheetHost({
    required this.onCreated,
    required this.onDisposed,
  });

  @override
  State<_AudioPlayerSheetHost> createState() => _AudioPlayerSheetHostState();
}

class _AudioPlayerSheetHostState extends State<_AudioPlayerSheetHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  final AudioPlayerSheetController _sheetCtrl =
      AudioPlayerSheetController.instance;
  final GlobalKey<NavigatorState> _playerNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey _sheetKey = GlobalKey();
  final GlobalKey _sharedArtKey = GlobalKey();

  Widget? _cachedExpandedPlayer;
  Map<String, dynamic>? _cachedExpandedRouteData;
  late final Widget _cachedMiniPreview;
  late final Widget _cachedSharedPoster;
  late final Widget _cachedBlurBackdrop;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      value: 0.0,
      duration: const Duration(milliseconds: 430),
    )
      ..addListener(_onProgressTick)
      ..addStatusListener(_onAnimationStatus);

    _cachedMiniPreview = MiniPlayer(
      screenSize: 0,
      isOverlayPreview: true,
    );

    _cachedBlurBackdrop = RepaintBoundary(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.28),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    _cachedSharedPoster = BlocBuilder<SongstreamBloc, SongstreamState>(
      buildWhen: songChanged,
      builder: (context, state) {
        Songmodel? current;
        if (state is LoadingState) {
          current = state.songData;
        } else if (state is PlayingState) {
          current = state.songData;
        } else if (state is PausedState) {
          current = state.songData;
        } else {
          current = _sheetCtrl.activeRouteData.value?['songdata'] as Songmodel?;
        }
        if (current == null || current.vId.isEmpty) {
          return const SizedBox.shrink();
        }
        final quality = HiveDataBaseSingleton.instance.getData.thumbnailQuality;
        final highResUrl = current.isLocal
            ? current.thumbnail
            : getHighResThumbnail(
                current.thumbnail,
                videoId: current.vId,
                quality: quality,
              );
        return AudioPlayerPosterImage(
          imageUrl: highResUrl,
          fallbackUrl: current.thumbnail,
          width: double.infinity,
          height: double.infinity,
          isLocal: current.isLocal,
        );
      },
    );

    widget.onCreated(this);
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      if (controller.value > 0.5 && controller.value < 1.0) {
        controller.value = 1.0;
      } else if (controller.value <= 0.5 && controller.value > 0.0) {
        controller.value = 0.0;
      }
    }
  }

  void _onProgressTick() {
    final v = controller.value;
    final active = v > 0.001;
    if (_sheetCtrl.isSheetActive.value != active) {
      _sheetCtrl.isSheetActive.value = active;
    }
    final showBodyPoster = v >= 0.99 || v <= 0.001;
    if (_sheetCtrl.showSharpPosterInBody.value != showBodyPoster) {
      _sheetCtrl.showSharpPosterInBody.value = showBodyPoster;
    }
  }

  @override
  void dispose() {
    controller.removeStatusListener(_onAnimationStatus);
    controller.removeListener(_onProgressTick);
    controller.dispose();
    widget.onDisposed(this);
    super.dispose();
  }

  Future<bool> _onBackPressed() async {
    if (controller.value <= 0.001) return false;
    final playerNav = _playerNavigatorKey.currentState;
    if (playerNav != null && playerNav.canPop()) {
      playerNav.pop();
      return true;
    }
    if (_sheetCtrl.onBackOverride?.call() == true) {
      return true;
    }
    _sheetCtrl.closePlayer();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final miniBgColor = isDark ? AppColors.darkNavBar : AppColors.lightNavBar;
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;
    final artHeight = math.min(width * 1.2, height * 0.66);

    final cachedExpandedPlayer = HeroControllerScope.none(
      child: Navigator(
        key: _playerNavigatorKey,
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, __, ___) =>
              ValueListenableBuilder<Map<String, dynamic>?>(
            valueListenable: _sheetCtrl.activeRouteData,
            builder: (context, routeData, _) {
              if (routeData == null) return const SizedBox.shrink();
              if (!identical(_cachedExpandedRouteData, routeData)) {
                _cachedExpandedRouteData = routeData;
                _cachedExpandedPlayer = AudioPlayerScreen(routeData: routeData);
              }
              return _cachedExpandedPlayer!;
            },
          ),
        ),
      ),
    );

    return BackButtonListener(
      onBackButtonPressed: _onBackPressed,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value.clamp(0.0, 1.0).toDouble();
          final isHidden = t <= 0.001;

          final fade = Curves.easeInOut.transform(t);
          final collapsedTop = _sheetCtrl._collapsedTop ??
              math.max(0.0, height - 64.0 - 58.0 - media.padding.bottom);
          final collapsedBottom =
              _sheetCtrl._collapsedBottom ?? (58.0 + media.padding.bottom);
          final sheetTop = collapsedTop * (1.0 - t);
          final sheetBottom = collapsedBottom * (1.0 - t);

          final miniRect = _sheetCtrl._miniArtRect ??
              Rect.fromLTWH(16.0, collapsedTop + 8.0, 48.0, 48.0);
          final expandedRect = Rect.fromLTWH(0.0, 0.0, width, artHeight);
          final artRect = Rect.lerp(miniRect, expandedRect, t)!;
          final artRadius = lerpDouble(8.0, 0.0, t) ?? 0.0;
          final posterFeather = 0.22 * t;
          final solidStop = (1.0 - posterFeather).clamp(0.0, 1.0);
          final showFloatingArt = !isHidden && t < 0.99;

          return Offstage(
            offstage: isHidden,
            child: Material(
              type: MaterialType.transparency,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  // Slot 0 (fixed): Background blur behind growing sheet while t < 0.99
                  Positioned.fill(
                    child: IgnorePointer(
                      child: (isHidden || t >= 0.99)
                          ? const SizedBox.shrink()
                          : Opacity(
                              opacity: fade,
                              child: _cachedBlurBackdrop,
                            ),
                    ),
                  ),

                  // Slot 1 (fixed): Growing sheet transitioning between MiniPlayer and AudioPlayer
                  Positioned(
                    key: _sheetKey,
                    left: 0,
                    right: 0,
                    top: sheetTop,
                    bottom: sheetBottom,
                    child: ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(9.0 * (1.0 - t)),
                      ),
                      child: ColoredBox(
                        color: Color.lerp(
                          miniBgColor,
                          theme.scaffoldBackgroundColor,
                          t,
                        )!,
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            // Collapsed MiniPlayer content fading & lifting away
                            Positioned.fill(
                              child: IgnorePointer(
                                ignoring: t > 0.10,
                                child: Opacity(
                                  opacity: 1.0 - fade,
                                  child: Transform.translate(
                                    offset: Offset(0, -8.0 * t),
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: _cachedMiniPreview,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Expanded AudioPlayer laid out at full-screen dimensions
                            Positioned.fill(
                              child: IgnorePointer(
                                ignoring: t < 0.08,
                                child: Opacity(
                                  opacity: fade,
                                  child: Transform.translate(
                                    offset: Offset(0, 15.0 * (1.0 - t)),
                                    child: OverflowBox(
                                      minWidth: width,
                                      maxWidth: width,
                                      minHeight: height,
                                      maxHeight: height,
                                      alignment: Alignment.topCenter,
                                      child: cachedExpandedPlayer,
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

                  // Slot 2 (fixed): Shared artwork flying from MiniPlayer Rect -> full-bleed poster Rect
                  Positioned.fromRect(
                    key: _sharedArtKey,
                    rect: artRect,
                    child: IgnorePointer(
                      ignoring: !showFloatingArt || t > 0.10,
                      child: Opacity(
                        opacity: showFloatingArt ? 1.0 : 0.0,
                        child: GestureDetector(
                          onTap:
                              t < 0.98 ? () => _sheetCtrl.settleTo(true) : null,
                          onVerticalDragStart: (details) =>
                              _sheetCtrl.startDrag(details, collapsedTop),
                          onVerticalDragUpdate: _sheetCtrl.updateDrag,
                          onVerticalDragEnd: _sheetCtrl.endDrag,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(artRadius),
                            child: posterFeather <= 0.005
                                ? _cachedSharedPoster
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
                                    child: _cachedSharedPoster,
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
      ),
    );
  }
}
