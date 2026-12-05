import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/full_artist_album_bloc/bloc/fullartistalbum_bloc.dart';
import 'package:nex_music/bloc/full_artist_playlist_bloc/bloc/full_artist_playlist_bloc.dart';
import 'package:nex_music/bloc/full_artist_songs_bloc/bloc/full_artist_bloc.dart';
import 'package:nex_music/bloc/full_artist_video_bloc/bloc/full_artist_video_bloc_bloc.dart';
import 'package:nex_music/bloc/saved_artists_bloc/bloc/saved_artists_bloc.dart';
import 'package:nex_music/core/ui_component/cacheimage.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/model/artistmodel.dart';
import 'package:nex_music/presentation/home/artist/artist_album.dart';
import 'package:nex_music/presentation/home/artist/artist_playlist.dart';
import 'package:nex_music/presentation/home/artist/artist_songs.dart';
import 'package:nex_music/presentation/home/artist/artist_videos.dart';
import 'package:nex_music/presentation/audio_player/widget/miniplayer.dart';
import 'package:nex_music/repository/home_repo/repository.dart';

class _SyncedTabScrollController extends ScrollController {
  _SyncedTabScrollController({
    required this.getInitialCollapse,
    this.onCreatePosition,
  });

  final double Function() getInitialCollapse;
  final void Function(double initialPixels)? onCreatePosition;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    final initial = getInitialCollapse();
    onCreatePosition?.call(initial);
    return ScrollPositionWithSingleContext(
      physics: physics,
      context: context,
      initialPixels: initial,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

class ArtistFullScreen extends StatefulWidget {
  final ArtistModel artist;
  const ArtistFullScreen({required this.artist, super.key});

  @override
  State<ArtistFullScreen> createState() => _ArtistFullScreenState();
}

class _ArtistFullScreenState extends State<ArtistFullScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final List<ScrollController> _tabScrollControllers;
  int _activeTabIndex = 0;
  final ValueNotifier<double> _activeOffset = ValueNotifier<double>(0.0);
  final List<double> _lastTabOffsets = [0.0, 0.0, 0.0, 0.0];
  bool _isSyncingScroll = false;
  ResultSortOption _sortOption = ResultSortOption.relevance;
  late ArtistModel _currentArtist;
  late final FullArtistSongBloc _songBloc;
  late final FullArtistVideoBloc _videoBloc;
  late final FullArtistAlbumBloc _albumBloc;
  late final FullArtistPlaylistBloc _playlistBloc;

  @override
  void initState() {
    super.initState();
    _currentArtist = widget.artist;

    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
    _tabController.animation!.addListener(_onTabAnimation);
    _tabScrollControllers = List.generate(4, (index) {
      final controller = _SyncedTabScrollController(
        getInitialCollapse: () =>
            _activeOffset.value.clamp(0.0, _currentMaxCollapse()),
        onCreatePosition: (initial) {
          _lastTabOffsets[index] = initial;
        },
      );
      controller.addListener(() => _onTabScroll(index));
      return controller;
    });

    final repo = context.read<Repository>();
    _songBloc = FullArtistSongBloc(repo);
    _videoBloc = FullArtistVideoBloc(repo);
    _albumBloc = FullArtistAlbumBloc(repo);
    _playlistBloc = FullArtistPlaylistBloc(repo);

    final artistId = _currentArtist.artist.artistId;
    final artistName = _currentArtist.artist.name;

    // Fetch new data
    if (artistId != null && artistId.isNotEmpty) {
      _songBloc.add(GetArtistSongsEvent(artistId: artistId));
    }
    _videoBloc.add(GetArtistVideosEvent(inputText: artistName));
    _albumBloc.add(GetArtistAlbumsEvent(artist: _currentArtist));
    _playlistBloc.add(GetFullArtistPlaylistEvent(inputText: artistName));

    // If thumbnail is empty or artistId is missing, resolve official artist details
    if (_currentArtist.thumbnail.isEmpty ||
        artistId == null ||
        artistId.isEmpty) {
      _loadArtistDetails();
    }
  }

  void _onTabChanged() {
    if (_activeTabIndex == _tabController.index) return;
    setState(() => _activeTabIndex = _tabController.index);
  }

  double _currentMaxCollapse() {
    if (!mounted) return 0.0;
    final screenSize = MediaQuery.sizeOf(context).height;
    final topPad = MediaQuery.paddingOf(context).top;
    final minHeaderHeight = topPad + kToolbarHeight + kTextTabBarHeight;
    final rawMaxHeight = topPad + screenSize * 0.45;
    final maxHeaderHeight =
        rawMaxHeight < minHeaderHeight ? minHeaderHeight : rawMaxHeight;
    return (maxHeaderHeight - minHeaderHeight).clamp(0.0, double.infinity);
  }

  void _syncOtherTabsHeaderCollapse(int activeIndex, double headerCollapse) {
    final maxCollapse = _currentMaxCollapse();
    final target = headerCollapse.clamp(0.0, maxCollapse);
    _isSyncingScroll = true;
    try {
      for (var i = 0; i < _tabScrollControllers.length; i++) {
        if (i == activeIndex) continue;
        final ctrl = _tabScrollControllers[i];
        if (!ctrl.hasClients) continue;
        // Only adjust tabs that haven't been scrolled past the header collapse
        // threshold; scrolled tabs keep their own independent scroll position.
        if (ctrl.offset <= maxCollapse + 0.5) {
          final clamped = target.clamp(0.0, ctrl.position.maxScrollExtent);
          if ((ctrl.offset - clamped).abs() > 0.5) {
            ctrl.jumpTo(clamped);
          }
          _lastTabOffsets[i] = ctrl.offset;
        }
      }
    } finally {
      _isSyncingScroll = false;
    }
  }

  void _onTabScroll(int index) {
    if (_isSyncingScroll || !_tabScrollControllers[index].hasClients) return;
    final newOffset = _tabScrollControllers[index].offset;
    final oldOffset = _lastTabOffsets[index];
    _lastTabOffsets[index] = newOffset;

    if (_tabController.index != index) return;

    final maxCollapse = _currentMaxCollapse();
    final delta = newOffset - oldOffset;
    if (delta.abs() < 0.0001) return;

    double nextHeader = _activeOffset.value;
    if (delta > 0) {
      if (newOffset < 0) {
        nextHeader = newOffset;
      } else {
        final base = oldOffset < 0 ? newOffset : _activeOffset.value + delta;
        nextHeader = base.clamp(0.0, maxCollapse);
      }
    } else {
      if (newOffset < 0) {
        nextHeader = newOffset;
      } else if (newOffset <= maxCollapse ||
          _activeOffset.value < maxCollapse) {
        nextHeader = (_activeOffset.value + delta).clamp(0.0, maxCollapse);
      } else {
        nextHeader = maxCollapse;
      }
    }

    _activeOffset.value = nextHeader;
    _syncOtherTabsHeaderCollapse(index, nextHeader);
  }

  void _onTabAnimation() {
    if (!mounted) return;
    final anim = _tabController.animation;
    if (anim == null) return;

    if (!_tabController.indexIsChanging &&
        (anim.value - _tabController.index).abs() < 0.0005) {
      if (_activeOffset.value < 0) {
        _activeOffset.value = 0.0;
      }
      _syncOtherTabsHeaderCollapse(
        _tabController.index,
        _activeOffset.value,
      );
    }
  }

  @override
  void didUpdateWidget(covariant ArtistFullScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artist.artist.artistId != widget.artist.artist.artistId ||
        oldWidget.artist.artist.name != widget.artist.artist.name) {
      _currentArtist = widget.artist;
      final artistId = _currentArtist.artist.artistId;
      final artistName = _currentArtist.artist.name;

      if (artistId != null && artistId.isNotEmpty) {
        _songBloc.add(GetArtistSongsEvent(artistId: artistId));
      }
      _videoBloc.add(GetArtistVideosEvent(inputText: artistName));
      _albumBloc.add(GetArtistAlbumsEvent(artist: _currentArtist));
      _playlistBloc.add(GetFullArtistPlaylistEvent(inputText: artistName));

      if (_currentArtist.thumbnail.isEmpty ||
          artistId == null ||
          artistId.isEmpty) {
        _loadArtistDetails();
      }
    }
  }

  Future<void> _loadArtistDetails() async {
    try {
      final resolved =
          await context.read<Repository>().resolveArtist(_currentArtist);
      if (!mounted) return;
      final hadNoId = _currentArtist.artist.artistId == null ||
          _currentArtist.artist.artistId!.isEmpty;
      if (resolved.thumbnail != _currentArtist.thumbnail ||
          resolved.artist.artistId != _currentArtist.artist.artistId) {
        setState(() {
          _currentArtist = resolved;
        });

        // If artistId was previously missing, now fetch artist songs with the resolved ID
        if (hadNoId &&
            resolved.artist.artistId != null &&
            resolved.artist.artistId!.isNotEmpty) {
          _songBloc
              .add(GetArtistSongsEvent(artistId: resolved.artist.artistId!));
          _albumBloc.add(GetArtistAlbumsEvent(artist: _currentArtist));
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _songBloc.close();
    _videoBloc.close();
    _albumBloc.close();
    _playlistBloc.close();
    _tabController.removeListener(_onTabChanged);
    _tabController.animation?.removeListener(_onTabAnimation);
    _tabController.dispose();
    for (final c in _tabScrollControllers) {
      c.dispose();
    }
    _activeOffset.dispose();
    super.dispose();
  }

  Widget _buildArtistImage() {
    if (_currentArtist.thumbnail.isNotEmpty) {
      return cacheImage(
        imageUrl: _currentArtist.thumbnail,
        width: double.infinity,
        height: double.infinity,
        islocal: false,
      );
    }

    return Container(
      color: const Color(0xFF1C1C44),
      width: double.infinity,
      height: double.infinity,
      child: Center(
        child: Icon(
          CupertinoIcons.person_solid,
          size: 80,
          color: Colors.white.withValues(alpha: 0.25),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context).height;
    final topPad = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    final minHeaderHeight = topPad + kToolbarHeight + kTextTabBarHeight;
    final rawMaxHeight = topPad + screenSize * 0.45;
    final maxHeaderHeight =
        rawMaxHeight < minHeaderHeight ? minHeaderHeight : rawMaxHeight;
    final maxCollapse =
        (maxHeaderHeight - minHeaderHeight).clamp(0.0, double.infinity);

    return MultiBlocProvider(
      providers: [
        BlocProvider<FullArtistSongBloc>.value(value: _songBloc),
        BlocProvider<FullArtistVideoBloc>.value(value: _videoBloc),
        BlocProvider<FullArtistAlbumBloc>.value(value: _albumBloc),
        BlocProvider<FullArtistPlaylistBloc>.value(value: _playlistBloc),
      ],
      child: Scaffold(
        bottomNavigationBar:
            SafeArea(child: MiniPlayer(screenSize: screenSize)),
        body: Stack(
          children: [
            TabBarView(
              controller: _tabController,
              children: [
                ArtistSongs(
                  artist: _currentArtist,
                  scrollController: _tabScrollControllers[0],
                  topPadding: maxHeaderHeight,
                  minHeaderHeight: minHeaderHeight,
                  sortOption: _sortOption,
                ),
                ArtistVideos(
                  artist: _currentArtist,
                  scrollController: _tabScrollControllers[1],
                  topPadding: maxHeaderHeight,
                  minHeaderHeight: minHeaderHeight,
                  sortOption: _sortOption,
                ),
                ArtistAlbum(
                  artist: _currentArtist,
                  scrollController: _tabScrollControllers[2],
                  topPadding: maxHeaderHeight,
                  minHeaderHeight: minHeaderHeight,
                  sortOption: _sortOption,
                ),
                ArtistPlaylist(
                  artist: _currentArtist,
                  scrollController: _tabScrollControllers[3],
                  topPadding: maxHeaderHeight,
                  minHeaderHeight: minHeaderHeight,
                  sortOption: _sortOption,
                ),
              ],
            ),
            ValueListenableBuilder<double>(
              valueListenable: _activeOffset,
              builder: (context, offset, _) {
                final collapseOffset = offset.clamp(0.0, maxCollapse);
                final stretchOffset = offset < 0 ? (-offset) : 0.0;
                final currentHeight =
                    maxHeaderHeight - collapseOffset + stretchOffset;
                final collapseFraction = maxCollapse > 0
                    ? (collapseOffset / maxCollapse).clamp(0.0, 1.0)
                    : 0.0;
                final isCollapsed = collapseOffset > (maxCollapse - 20);
                final heroTitleOpacity =
                    (1.0 - collapseFraction * 1.6).clamp(0.0, 1.0);

                return Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: currentHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Non-interactive artist artwork & hero title so vertical
                      // drags pass through to the active tab's scrollable.
                      IgnorePointer(
                        child: ClipRect(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                color: const Color(0xFF1C1C44),
                                child: _buildArtistImage(),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.1),
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.5),
                                      Colors.black.withValues(alpha: 0.9),
                                    ],
                                    stops: const [0.0, 0.4, 0.7, 1.0],
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: kTextTabBarHeight + 14,
                                left: 20,
                                right: 20,
                                child: Opacity(
                                  opacity: heroTitleOpacity,
                                  child: Text(
                                    _currentArtist.artist.name,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'System',
                                      color: Colors.white,
                                      fontSize: 32,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                color: theme.scaffoldBackgroundColor
                                    .withValues(alpha: collapseFraction),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Top toolbar (Back, collapsed title, Save Artist)
                      Positioned(
                        top: topPad,
                        left: 0,
                        right: 0,
                        height: kToolbarHeight,
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(CupertinoIcons.chevron_back,
                                  color: Colors.red, size: 28),
                              onPressed: () => context.pop(),
                            ),
                            Expanded(
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: isCollapsed ? 1.0 : 0.0,
                                child: Text(
                                  _currentArtist.artist.name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurface,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: ResultFilterMenuButton(
                                selectedOption: _sortOption,
                                supportsDuration: _activeTabIndex < 2,
                                onSelected: (option) {
                                  setState(() => _sortOption = option);
                                },
                              ),
                            ),
                            BlocBuilder<SavedArtistsBloc, SavedArtistsState>(
                              builder: (context, state) {
                                bool isSaved = false;
                                final artistId = _currentArtist.artist.artistId;
                                if (artistId != null && artistId.isNotEmpty) {
                                  if (state is IsArtistSavedState &&
                                      state.artistId == artistId) {
                                    isSaved = state.isSaved;
                                  } else {
                                    context.read<SavedArtistsBloc>().add(
                                          IsArtistSavedEvent(
                                              artistId: artistId),
                                        );
                                  }
                                }
                                return IconButton(
                                  icon: Icon(
                                    isSaved
                                        ? CupertinoIcons
                                            .person_crop_circle_badge_minus
                                        : CupertinoIcons
                                            .person_crop_circle_badge_plus,
                                    color: isSaved
                                        ? const Color(0xFFFF3B30)
                                        : (isCollapsed
                                            ? theme.colorScheme.onSurface
                                            : Colors.white),
                                    size: 28,
                                  ),
                                  onPressed: () {
                                    if (artistId != null &&
                                        artistId.isNotEmpty) {
                                      if (isSaved) {
                                        context.read<SavedArtistsBloc>().add(
                                              RemoveFromSavedArtistsEvent(
                                                  artistId: artistId),
                                            );
                                      } else {
                                        context.read<SavedArtistsBloc>().add(
                                              AddToSavedArtistsEvent(
                                                  artist: _currentArtist),
                                            );
                                      }
                                    }
                                  },
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                        ),
                      ),
                      // Pinned TabBar at bottom of header
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: kTextTabBarHeight,
                        child: Container(
                          color: theme.scaffoldBackgroundColor,
                          child: TabBar(
                            controller: _tabController,
                            isScrollable: true,
                            tabAlignment: TabAlignment.center,
                            indicatorColor: Colors.redAccent,
                            indicatorWeight: 2,
                            dividerColor:
                                theme.dividerColor.withValues(alpha: 0.2),
                            labelColor: Colors.redAccent,
                            unselectedLabelColor: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                            labelStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              letterSpacing: -0.2,
                            ),
                            tabs: const [
                              Tab(text: "Songs"),
                              Tab(text: "Videos"),
                              Tab(text: "Albums"),
                              Tab(text: "Playlists"),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
