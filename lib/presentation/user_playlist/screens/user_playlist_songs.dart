import 'dart:math' as math;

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
import 'package:nex_music/presentation/playlist/widget/collapsing_playlist_header.dart';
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
  final ValueNotifier<double> _scrollCollapseNotifier = ValueNotifier(0.0);
  late final AnimationController _headerCollapseController;
  late final Listenable _headerProgressListenable;
  List<Songmodel> _playlistSongs = [];
  bool _isSearching = false;
  bool _isSearchFocused = false;
  bool _isRestoringHeaderAfterSearch = false;
  bool _wasAlreadyCollapsedForSearch = false;
  bool _animatingSearchScrollOffset = false;
  double _searchCollapseStartScrollOffset = 0.0;
  String _currentSearchQuery = '';
  double? _scrollOffsetBeforeSearch;

  double get _expandedHeaderHeight => MediaQuery.sizeOf(context).height * 0.45;
  double get _collapseOffset => _expandedHeaderHeight - kToolbarHeight;

  double get _effectiveHeaderCollapse {
    if (_isRestoringHeaderAfterSearch) return 1.0;
    return math
        .max(_scrollCollapseNotifier.value, _headerCollapseController.value)
        .clamp(0.0, 1.0);
  }

  void _animateHeaderTo(double target, {required bool syncScrollOffset}) {
    _animatingSearchScrollOffset =
        syncScrollOffset && _searchCollapseStartScrollOffset > 0;
    if ((_headerCollapseController.value - target).abs() < 0.001) {
      _headerCollapseController.value = target;
      _animatingSearchScrollOffset = false;
      return;
    }
    final ticker = _headerCollapseController.animateTo(
      target,
      curve: target >= 0.5
          ? CollapsingHeaderCurves.searchCollapse
          : CollapsingHeaderCurves.searchExpand,
    );
    ticker.whenComplete(() {
      if (mounted) _animatingSearchScrollOffset = false;
    });
  }

  void _onHeaderCollapseTick() {
    if (!mounted) return;
    if (_scrollController.hasClients && _animatingSearchScrollOffset) {
      final targetOffset = _searchCollapseStartScrollOffset *
          (1 - _headerCollapseController.value);
      final clamped = targetOffset.clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      if ((_scrollController.offset - clamped).abs() > 0.5) {
        _scrollController.jumpTo(clamped);
      }
    }
    setState(() {});
  }

  void _captureScrollStateBeforeSearch() {
    if (_scrollOffsetBeforeSearch != null) return;

    final offset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final alreadyCollapsed = offset >= _collapseOffset;
    _scrollOffsetBeforeSearch = offset;
    _wasAlreadyCollapsedForSearch = alreadyCollapsed;
    _searchCollapseStartScrollOffset = alreadyCollapsed ? 0.0 : offset;
  }

  void _clearSearchScrollState() {
    _scrollOffsetBeforeSearch = null;
    _wasAlreadyCollapsedForSearch = false;
    _searchCollapseStartScrollOffset = 0.0;
    _animatingSearchScrollOffset = false;
  }

  void _handleSearchFocusChanged(bool hasFocus) {
    if (_isSearchFocused == hasFocus) return;

    if (hasFocus) {
      _captureScrollStateBeforeSearch();
      setState(() => _isSearchFocused = true);

      // If the user is already scrolled past the expanded header, the
      // SliverAppBar is already collapsed visually. Leave expandedHeight and
      // scrollController untouched so the visible song does not move at all.
      if (_wasAlreadyCollapsedForSearch && !_isSearching) {
        return;
      }

      if (_headerCollapseController.value < 1) {
        _animateHeaderTo(
          1,
          syncScrollOffset: _searchCollapseStartScrollOffset > 0,
        );
      }
      return;
    }

    setState(() => _isSearchFocused = false);

    if (_isSearching || _isRestoringHeaderAfterSearch) return;

    if (_headerCollapseController.value <= 0) {
      _clearSearchScrollState();
      return;
    }

    final currentOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    if (currentOffset > 1.0) {
      _restoreHeaderAfterSearch(currentOffset + _collapseOffset);
    } else {
      final startOffset = _searchCollapseStartScrollOffset;
      _animateHeaderTo(0, syncScrollOffset: startOffset > 0);
      _scrollOffsetBeforeSearch = null;
      _wasAlreadyCollapsedForSearch = false;
    }
  }

  void _handleSearchQueryChanged(String query) {
    _currentSearchQuery = query;
    final hasQuery = query.trim().isNotEmpty;

    if (hasQuery) {
      if (!_isSearching) {
        final currentOffset =
            _scrollController.hasClients ? _scrollController.offset : 0.0;
        final currentlyCollapsed = _headerCollapseController.value == 0.0 &&
            currentOffset >= _collapseOffset;
        if (_headerCollapseController.value == 0.0) {
          _scrollOffsetBeforeSearch = currentOffset;
          _wasAlreadyCollapsedForSearch = currentlyCollapsed;
          _searchCollapseStartScrollOffset =
              currentlyCollapsed ? 0.0 : currentOffset;
        }
        _animatingSearchScrollOffset = false;
        setState(() {
          _isSearching = true;
          _isRestoringHeaderAfterSearch = false;
        });

        if (currentlyCollapsed) {
          _headerCollapseController.value = 1.0;
          if (_scrollController.hasClients && _scrollController.offset != 0.0) {
            _scrollController.jumpTo(0.0);
          }
        } else if (_headerCollapseController.value < 1) {
          _animateHeaderTo(
            1,
            syncScrollOffset: _searchCollapseStartScrollOffset > 0,
          );
        }
      }
      return;
    }

    if (!_isSearching) return;

    if (_wasAlreadyCollapsedForSearch) {
      final savedOffset = _scrollOffsetBeforeSearch ?? _collapseOffset;
      _restoreHeaderAfterSearch(savedOffset);
      return;
    }

    setState(() => _isSearching = false);
    if (!_isSearchFocused && _headerCollapseController.value > 0) {
      final currentOffset =
          _scrollController.hasClients ? _scrollController.offset : 0.0;
      if (currentOffset > 1.0) {
        _restoreHeaderAfterSearch(currentOffset + _collapseOffset);
      } else {
        final startOffset = _searchCollapseStartScrollOffset;
        _animateHeaderTo(0, syncScrollOffset: startOffset > 0);
        _scrollOffsetBeforeSearch = null;
        _wasAlreadyCollapsedForSearch = false;
      }
    }
  }

  void _restoreHeaderAfterSearch(double targetScrollOffset) {
    _animatingSearchScrollOffset = false;
    setState(() {
      _isSearching = false;
      _isRestoringHeaderAfterSearch = true;
    });
    _headerCollapseController.value = 0.0;

    // Restore the exact scroll position after the unfiltered list and full
    // SliverAppBar extent are laid out, while keeping the artwork covered.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _currentSearchQuery.trim().isNotEmpty) return;

      var resolvedOffset = targetScrollOffset;
      if (_scrollController.hasClients) {
        final maxScrollExtent = _scrollController.position.maxScrollExtent;
        final desiredOffset = targetScrollOffset > _collapseOffset
            ? targetScrollOffset
            : _collapseOffset;
        resolvedOffset = desiredOffset.clamp(0.0, maxScrollExtent).toDouble();
        if ((_scrollController.offset - resolvedOffset).abs() > 0.5) {
          _scrollController.jumpTo(resolvedOffset);
        }
      }

      setState(() {
        _isRestoringHeaderAfterSearch = false;
        _scrollCollapseNotifier.value = _collapseOffset > 0
            ? (resolvedOffset / _collapseOffset).clamp(0.0, 1.0)
            : 0.0;
        _clearSearchScrollState();
      });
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
    )..addListener(_onHeaderCollapseTick);
    _headerProgressListenable = Listenable.merge([
      _scrollCollapseNotifier,
      _headerCollapseController,
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<UserPlaylistSongBloc>()
          .add(GetuserPlaylistSongsEvent(playlistName: _playlistName));
    });

    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;

    final collapseOffset = _collapseOffset;
    final nextProgress = collapseOffset > 0
        ? (_scrollController.offset / collapseOffset).clamp(0.0, 1.0)
        : 0.0;
    if ((_scrollCollapseNotifier.value - nextProgress).abs() > 0.002 ||
        (nextProgress == 0.0 && _scrollCollapseNotifier.value != 0.0) ||
        (nextProgress == 1.0 && _scrollCollapseNotifier.value != 1.0)) {
      _scrollCollapseNotifier.value = nextProgress;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _scrollCollapseNotifier.dispose();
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
                        child: CollapsingGlassIconButton(
                          icon: CupertinoIcons.chevron_back,
                          tooltip: 'Back',
                          progressListenable: _headerProgressListenable,
                          progressBuilder: () => _effectiveHeaderCollapse,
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
                    title: CollapsingHeaderTitle(
                      progressListenable: _headerProgressListenable,
                      progressBuilder: () => _effectiveHeaderCollapse,
                      title: _playlistName,
                    ),
                    centerTitle: true,
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: CollapsingGlassIconButton(
                          icon: CupertinoIcons.share,
                          tooltip: 'Share',
                          progressListenable: _headerProgressListenable,
                          progressBuilder: () => _effectiveHeaderCollapse,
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
                      collapseMode: CollapseMode.pin,
                      stretchModes: const [
                        StretchMode.zoomBackground,
                        StretchMode.blurBackground,
                      ],
                      background: CollapsingHeaderBackground(
                        progressListenable: _headerProgressListenable,
                        progressBuilder: () => _effectiveHeaderCollapse,
                        artwork: widget.thumbnail != null &&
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
                        headerContent: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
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
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  CollapsingGlassIconButton(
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
                                      borderRadius: BorderRadius.circular(30),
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
                                        context.read<ss.SongstreamBloc>().add(
                                              ss.PlaySongFromPlaylistEvent(
                                                songData: _playlistSongs.first,
                                                songIndex: 0,
                                                playlistSongs: _playlistSongs,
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
                                  CollapsingGlassIconButton(
                                    icon: CupertinoIcons.shuffle,
                                    tooltip: 'Shuffle',
                                    bubbleSize: 42,
                                    onPressed: () {
                                      if (_playlistSongs.isEmpty) return;
                                      final shuffled = List<Songmodel>.from(
                                          _playlistSongs)
                                        ..shuffle();
                                      context.read<ss.SongstreamBloc>().add(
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
