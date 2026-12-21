import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart' as ss;
import 'package:nex_music/bloc/user_playlist_songs_bloc/bloc/user_playlist_song_bloc.dart';
import 'package:nex_music/core/ui_component/cacheimage.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';
import 'package:share_plus/share_plus.dart';
import 'package:nex_music/bloc/user_playlist_bloc/bloc/user_playlist_bloc.dart';
import '../widgets/user_playlist_constants.dart';

class UserPlaylistSongs extends StatefulWidget {
  static const routeName = "/userplaylistsongs";
  final String? playlistName;
  final String? thumbnail;
  final int? colorValue;

  const UserPlaylistSongs({
    super.key,
    this.playlistName,
    this.thumbnail,
    this.colorValue,
  });

  @override
  State<UserPlaylistSongs> createState() => _UserPlaylistSongsState();
}

class _UserPlaylistSongsState extends State<UserPlaylistSongs>
    with SingleTickerProviderStateMixin {
  static const _songSortOptions = [
    ResultSortOption.recent,
    ResultSortOption.popular,
    ResultSortOption.durationAsc,
    ResultSortOption.durationDesc,
    ResultSortOption.nameAsc,
    ResultSortOption.nameDesc,
  ];

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _headerCollapseController;
  List<Songmodel> _playlistSongs = [];
  bool _isCollapsed = false;
  bool _isSearching = false;
  bool _isSearchFocused = false;
  bool _isRestoringHeaderAfterSearch = false;
  String _currentSearchQuery = '';
  double? _scrollOffsetBeforeSearch;

  bool get _isSearchHeaderCompact =>
      _isSearching || _isSearchFocused || _isRestoringHeaderAfterSearch;

  void _syncHeaderCollapseAnimation() {
    if (_isSearchHeaderCompact &&
        _headerCollapseController.value < 1 &&
        _headerCollapseController.status != AnimationStatus.forward) {
      _headerCollapseController.animateTo(
        1,
        curve: Curves.easeInOutCubic,
      );
    } else if (!_isSearchHeaderCompact &&
        _headerCollapseController.value > 0 &&
        _headerCollapseController.status != AnimationStatus.reverse) {
      _headerCollapseController.animateTo(
        0,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _captureScrollOffsetBeforeSearch() {
    if (_scrollOffsetBeforeSearch != null) return;

    final expandedHeight = MediaQuery.sizeOf(context).height * 0.45;
    final collapseThreshold = expandedHeight - kToolbarHeight - 20;
    final offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    if (_isCollapsed || offset > collapseThreshold) {
      _scrollOffsetBeforeSearch = offset;
    }
  }

  void _handleSearchFocusChanged(bool hasFocus) {
    if (_isSearchFocused == hasFocus) return;
    if (hasFocus) _captureScrollOffsetBeforeSearch();

    setState(() => _isSearchFocused = hasFocus);

    if (!hasFocus &&
        !_isSearching &&
        !_isRestoringHeaderAfterSearch &&
        _scrollOffsetBeforeSearch != null) {
      _restoreHeaderAfterSearch(_scrollOffsetBeforeSearch!);
    } else {
      _syncHeaderCollapseAnimation();
    }
  }

  void _handleSearchQueryChanged(String query) {
    _currentSearchQuery = query;
    final hasQuery = query.trim().isNotEmpty;

    if (hasQuery) {
      if (!_isSearching) {
        _captureScrollOffsetBeforeSearch();
        setState(() {
          _isSearching = true;
          _isRestoringHeaderAfterSearch = false;
        });
        _syncHeaderCollapseAnimation();
      }
      return;
    }

    if (!_isSearching) return;
    final scrollOffset = _scrollOffsetBeforeSearch;
    if (scrollOffset == null) {
      setState(() => _isSearching = false);
      _syncHeaderCollapseAnimation();
      return;
    }

    _restoreHeaderAfterSearch(scrollOffset);
  }

  void _restoreHeaderAfterSearch(double scrollOffset) {
    setState(() {
      _isSearching = false;
      _isRestoringHeaderAfterSearch = true;
    });
    _syncHeaderCollapseAnimation();

    // Restore the old position after the unfiltered list has its scroll extent
    // back, while keeping the artwork covered until the header is collapsed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _currentSearchQuery.trim().isNotEmpty) return;

      if (_scrollController.hasClients) {
        final maxScrollExtent = _scrollController.position.maxScrollExtent;
        final collapseOffset =
            MediaQuery.sizeOf(context).height * 0.45 - kToolbarHeight;
        final desiredOffset =
            scrollOffset > collapseOffset ? scrollOffset : collapseOffset;
        final targetOffset =
            desiredOffset.clamp(0.0, maxScrollExtent).toDouble();
        if (_scrollController.offset != targetOffset) {
          _scrollController.jumpTo(targetOffset);
        }
      }

      setState(() {
        _isRestoringHeaderAfterSearch = false;
        _scrollOffsetBeforeSearch = null;
      });
      _syncHeaderCollapseAnimation();
    });
  }

  String get _playlistName {
    if (widget.playlistName != null) return widget.playlistName!;
    return ModalRoute.of(context)?.settings.arguments as String? ?? 'Playlist';
  }

  @override
  void initState() {
    super.initState();
    _headerCollapseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<UserPlaylistSongBloc>()
          .add(GetuserPlaylistSongsEvent(playlistName: _playlistName));
    });

    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;

    final screenSize = MediaQuery.sizeOf(context);
    final expandedHeight = screenSize.height * 0.45;
    final threshold = expandedHeight - kToolbarHeight - 20;

    if (_scrollController.offset > threshold && !_isCollapsed) {
      setState(() {
        _isCollapsed = true;
      });
    } else if (_scrollController.offset <= threshold && _isCollapsed) {
      setState(() {
        _isCollapsed = false;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _headerCollapseController.dispose();
    super.dispose();
  }

  void _showDeleteConfirmation(BuildContext context) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete Playlist'),
        content: Text(
            'Are you sure you want to delete "$_playlistName"? This action cannot be undone.'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              context
                  .read<UserPlaylistBloc>()
                  .add(DeleteUserPlaylistEvent(playlistName: _playlistName));
              Navigator.pop(ctx); // Close dialog
              context.pop(); // Go back to library
              showSnackbar(context, "Playlist deleted");
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final expandedHeight = screenSize.height * 0.45;
    final collapseProgress = _headerCollapseController.value;
    final artworkCoverProgress = const Interval(
      0.14,
      1,
      curve: Curves.easeInOutCubic,
    ).transform(collapseProgress);
    final titleProgress = const Interval(
      0.52,
      1,
      curve: Curves.easeOutCubic,
    ).transform(collapseProgress);
    final animatedExpandedHeight = expandedHeight +
        (kToolbarHeight - expandedHeight) * collapseProgress;
    final currentState = context.watch<ss.SongstreamBloc>().state;
    double bottomPadding = (currentState is ss.PausedState ||
            currentState is ss.PlayingState ||
            currentState is ss.LoadingState)
        ? 90.0
        : 0.0;

    return Scaffold(
      body: BlocBuilder<UserPlaylistSongBloc, UserPlaylistSongState>(
        buildWhen: (previous, current) => previous != current,
        builder: (context, state) {
          bool isLoading = true;
          Stream<List<Songmodel>>? songStream;

          if (state is UserPlaylistSongSongsDataState) {
            isLoading = false;
            songStream = state.data;
          }

          if (isLoading) {
            return const Center(
                child:
                    CupertinoActivityIndicator(color: Colors.red, radius: 15));
          }

          return StreamBuilder<List<Songmodel>>(
            stream: songStream,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CupertinoActivityIndicator(
                        color: Colors.red, radius: 15));
              } else if (snapshot.hasError) {
                return Center(child: Text(snapshot.error.toString()));
              }

              final songsData = snapshot.data ?? [];
              _playlistSongs = songsData;
              final int totalSongs = _playlistSongs.length;

              return CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                    surfaceTintColor: Colors.transparent,
                    expandedHeight: animatedExpandedHeight,
                    pinned: true,
                    stretch: true,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    systemOverlayStyle: SystemUiOverlayStyle.light,
                    leadingWidth: 50,
                    leading: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Center(
                        child: _PlaylistGlassIconButton(
                          icon: CupertinoIcons.chevron_back,
                          tooltip: 'Back',
                          onPressed: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                        ),
                      ),
                    ),
                    title: Opacity(
                      opacity: _isCollapsed ? 1.0 : titleProgress,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          _playlistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    centerTitle: true,
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _PlaylistGlassIconButton(
                          icon: CupertinoIcons.share,
                          tooltip: 'Share',
                          onPressed: () async {
                            await SharePlus.instance.share(
                              ShareParams(
                                title: _playlistName,
                                text: "Check out my playlist: $_playlistName",
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      stretchModes: const [
                        StretchMode.zoomBackground,
                        StretchMode.blurBackground,
                      ],
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            height: 30,
                            color: Theme.of(context).scaffoldBackgroundColor,
                            child: widget.thumbnail != null &&
                                    widget.thumbnail!.isNotEmpty
                                ? cacheImage(
                                    imageUrl: widget.thumbnail!,
                                    width: double.infinity,
                                    height: double.infinity,
                                    isRecommendedPlaylist: true,
                                  )
                                : Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          widget.colorValue != null
                                              ? Color(widget.colorValue!)
                                              : kPrimary,
                                          widget.colorValue != null
                                              ? Color(widget.colorValue!)
                                                  .withValues(alpha: 0.6)
                                              : kPrimary.withValues(alpha: 0.6),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.music_note,
                                          color: Colors.white, size: 80),
                                    ),
                                  ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.1),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.4),
                                  Colors.black.withValues(alpha: 0.85),
                                ],
                                stops: const [0.0, 0.4, 0.7, 1.0],
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20),
                                  child: Text(
                                    _playlistName,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'System',
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  "$totalSongs SONGS",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.7),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 16, 20, 16),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      _PlaylistGlassIconButton(
                                        icon: CupertinoIcons.delete,
                                        tooltip: 'Delete playlist',
                                        iconColor: Colors.red,
                                        bubbleSize: 42,
                                        onPressed: () =>
                                            _showDeleteConfirmation(context),
                                      ),
                                      const SizedBox(width: 18),
                                      Container(
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(30),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.2),
                                              blurRadius: 14,
                                              offset: const Offset(0, 5),
                                            ),
                                          ],
                                        ),
                                        child: TextButton.icon(
                                          onPressed: () {
                                            if (_playlistSongs.isEmpty) return;
                                            context
                                                .read<ss.SongstreamBloc>()
                                                .add(
                                                  ss.PlaySongFromPlaylistEvent(
                                                    songData:
                                                        _playlistSongs.first,
                                                    songIndex: 0,
                                                    playlistSongs:
                                                        _playlistSongs,
                                                  ),
                                                );
                                          },
                                          icon: const Icon(
                                            CupertinoIcons.play_fill,
                                            size: 19,
                                          ),
                                          label: const Text(
                                            'Play',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.black,
                                            backgroundColor: Colors.white,
                                            minimumSize: const Size(120, 44),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 30),
                                            shape: const StadiumBorder(),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 18),
                                      _PlaylistGlassIconButton(
                                        icon: CupertinoIcons.shuffle,
                                        tooltip: 'Shuffle',
                                        bubbleSize: 42,
                                        onPressed: () {
                                          if (_playlistSongs.isEmpty) return;
                                          final shuffled =
                                              List<Songmodel>.from(
                                                  _playlistSongs)
                                                ..shuffle();
                                          context
                                              .read<ss.SongstreamBloc>()
                                              .add(
                                                ss.PlaySongFromPlaylistEvent(
                                                  songData: shuffled.first,
                                                  songIndex: 0,
                                                  playlistSongs: shuffled,
                                                ),
                                              );
                                          showSnackbar(context, 'Shuffling...');
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Positioned.fill(
                          child: ColoredBox(
                            color: Theme.of(context)
                                .scaffoldBackgroundColor
                                .withValues(alpha: artworkCoverProgress),
                          ),
                        ),
                        ],
                      ),
                    ),
                  ),
                  ResultFilterWrapper.songs(
                    items: _playlistSongs,
                    asSliver: true,
                    initialSortOption: ResultSortOption.recent,
                    neutralSortOption: ResultSortOption.recent,
                    availableSortOptions: _songSortOptions,
                    dateOf: (song) =>
                        ResultFilterWrapper.metadataDateValue(song.timestamp) ??
                        song.date,
                    showSearchBar: true,
                    showFilterBar: true,
                    onSearchQueryChanged: _handleSearchQueryChanged,
                    onSearchFocusChanged: _handleSearchFocusChanged,
                    searchPlaceholder: 'Find songs in playlist',
                    builder: (context, filteredSongs) {
                      if (filteredSongs.isEmpty) {
                        return const SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Text(
                              'No Song found!',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        );
                      }

                      return SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, i) {
                            return RecentSongTile(
                              songData: filteredSongs[i],
                              songIndex: i,
                              showDelete: true,
                              tabRouteENUM: TabRouteENUM.playlist,
                              playlistSongs: filteredSongs,
                              playlistName: _playlistName,
                            );
                          },
                          childCount: filteredSongs.length,
                        ),
                      );
                    },
                  ),
                  SliverPadding(
                      padding: EdgeInsets.only(bottom: bottomPadding + 20)),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PlaylistGlassIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color iconColor;
  final double bubbleSize;

  const _PlaylistGlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconColor = Colors.white,
    this.bubbleSize = 38,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onPressed,
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              width: bubbleSize,
              height: bubbleSize,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.32),
                  width: 0.8,
                ),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
          ),
        ),
      ),
    );
  }
}
