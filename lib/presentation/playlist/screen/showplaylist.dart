import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/playlist_bloc/playlist_bloc.dart';
import 'package:nex_music/bloc/saved_playlists_bloc/bloc/saved_playlists_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart' as ss;
import 'package:nex_music/core/ui_component/cacheimage.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/playlistmodel.dart';
import 'package:nex_music/model/saved_playlist_model.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/audio_player/widget/miniplayer.dart';
import 'package:nex_music/presentation/playlist/widget/collapsing_playlist_header.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';
import 'package:share_plus/share_plus.dart';

class ShowPlaylist extends StatefulWidget {
  static const routeName = "/showplaylist";
  final PlayListmodel playlistData;
  final bool isAlbum;

  const ShowPlaylist(
      {super.key, required this.playlistData, this.isAlbum = false});

  @override
  State<ShowPlaylist> createState() => _ShowPlaylistState();
}

class _ShowPlaylistState extends State<ShowPlaylist>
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

      // If the user is already scrolled past the expanded header (e.g. song #20),
      // the SliverAppBar is already collapsed visually. Leave expandedHeight and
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
      // User scrolled down while header was compact (expandedHeight == kToolbarHeight).
      // Expand back while adding heightDelta to scroll offset so the same song stays put.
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
          // Header is already visually collapsed; snap expandedHeight down
          // without animating and show matching results from the top.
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
    context.read<PlaylistBloc>().add(GetPlaylistEvent(
          playlistId: widget.playlistData.playListId,
          playlistName: widget.playlistData.playlistName,
          isAlbum: widget.isAlbum,
        ));
    context
        .read<SavedPlaylistsBloc>()
        .add(IsPlaylistSavedEvent(playlistId: widget.playlistData.playListId));

    // Add listener to handle title visibility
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

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final state = context.read<PlaylistBloc>().state;
      if (state is PlaylistDataState && !state.isLoading) {
        context.read<PlaylistBloc>().add(
              LoadMoreSongsEvent(
                playlistId: widget.playlistData.playListId,
                isAlbum: widget.isAlbum,
              ),
            );
      }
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

  void _showRemoveConfirmation(BuildContext context) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Remove from Library'),
        content: Text(
            'Are you sure you want to remove "${widget.playlistData.playlistName}" from your library?'),
        actions: [
          CupertinoDialogAction(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              context.read<SavedPlaylistsBloc>().add(
                    RemoveFromSavedPlaylistsEvent(
                      playlistId: widget.playlistData.playListId,
                    ),
                  );
              Navigator.pop(ctx);
              showSnackbar(context, "Removed from library");
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  Widget _buildLibraryActionButton(BuildContext context) {
    return BlocBuilder<SavedPlaylistsBloc, SavedPlaylistsState>(
      builder: (context, state) {
        var isSaved = false;
        if (state is IsPlaylistSavedState &&
            state.playlistId == widget.playlistData.playListId) {
          isSaved = state.isSaved;
        } else if (state is SavedPlaylistsDataState &&
            state.lastPlaylistId == widget.playlistData.playListId) {
          isSaved = state.lastIsSaved ?? false;
        }

        return CollapsingGlassIconButton(
          icon: isSaved ? CupertinoIcons.delete : CupertinoIcons.add,
          tooltip: isSaved ? 'Remove from library' : 'Add to library',
          iconColor: isSaved ? Colors.red : Colors.white,
          bubbleSize: 42,
          onPressed: () {
            if (isSaved) {
              _showRemoveConfirmation(context);
              return;
            }

            final savedModel = SavedPlaylistModel(
              playListId: widget.playlistData.playListId,
              playlistName: widget.playlistData.playlistName,
              artistBasic: widget.playlistData.artistBasic,
              thumbnail: widget.playlistData.thumbnail,
              isAlbum: widget.isAlbum,
            );
            context.read<SavedPlaylistsBloc>().add(
                  AddToSavedPlaylistsEvent(playlist: savedModel),
                );
            showSnackbar(context, 'Added to library');
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final expandedHeight = screenSize.height * 0.45;
    final collapseProgress = _headerCollapseController.value;
    final animatedExpandedHeight = expandedHeight +
        (kToolbarHeight - expandedHeight) * collapseProgress;

    // Calculate bottom padding for the mini-player
    // final currentState = context.watch<ss.SongstreamBloc>().state;
    // double bottomPadding = (currentState is ss.PausedState ||
    //         currentState is ss.PlayingState ||
    //         currentState is ss.LoadingState)
    //     ? 90.0
    //     : 0.0;

    return BlocBuilder<PlaylistBloc, PlaylistState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, playlistState) {
        if (playlistState is ErrorState) {
          return Scaffold(
            appBar: AppBar(
              elevation: 0,
              leading: IconButton(
                icon: const Icon(CupertinoIcons.back),
                onPressed: () => context.pop(),
              ),
            ),
            body: Center(
              child: Text(
                playlistState.errorMessage,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            bottomNavigationBar: MiniPlayer(
              screenSize: MediaQuery.sizeOf(context).width,
            ),
          );
        }

        // Data Extraction
        final bool isLoading = playlistState is! PlaylistDataState;
        final List<Songmodel> songs = playlistState is PlaylistDataState
            ? playlistState.playlistSongs
            : [];
        final int totalSongs =
            playlistState is PlaylistDataState ? playlistState.totalSongs : 0;
        final bool isLoadingMore = playlistState is PlaylistDataState
            ? playlistState.isLoading
            : false;

        // Pagination is now handled by _scrollListener

        return Scaffold(
          body: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. The Sliver App Bar (Collapsing Header)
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
                      onPressed: () => context.pop(),
                    ),
                  ),
                ),

                // Smoothly fade and slide the compact title in as header collapses.
                title: CollapsingHeaderTitle(
                  progressListenable: _headerProgressListenable,
                  progressBuilder: () => _effectiveHeaderCollapse,
                  title: widget.playlistData.playlistName,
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
                            title: widget.playlistData.playlistName,
                            text:
                                "Check out this playlist: ${widget.playlistData.playlistName}\nhttps://music.youtube.com/playlist?list=${widget.playlistData.playListId}",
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
                    artwork: cacheImage(
                      imageUrl: widget.playlistData.thumbnail,
                      width: double.infinity,
                      height: double.infinity,
                      isRecommendedPlaylist: true,
                    ),
                    headerContent: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Metadata
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            widget.playlistData.playlistName,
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
                          isLoading ? "Loading..." : "$totalSongs SONGS",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildLibraryActionButton(context),
                              const SizedBox(width: 18),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: TextButton.icon(
                                  onPressed: () async {
                                    if (songs.isEmpty) return;
                                    context.read<ss.SongstreamBloc>().add(
                                          ss.PlaySongFromPlaylistEvent(
                                            songData: songs.first,
                                            songIndex: 0,
                                            playlistSongs: songs,
                                          ),
                                        );

                                    if (songs.length < totalSongs) {
                                      final repository = context
                                          .read<PlaylistBloc>()
                                          .repository;
                                      var fetchIndex = songs.length;
                                      final allSongs =
                                          List<Songmodel>.from(songs);
                                      while (fetchIndex < totalSongs) {
                                        try {
                                          final data =
                                              await repository.getPlayList(
                                            widget.playlistData.playListId,
                                            fetchIndex,
                                            isAlbum: widget.isAlbum,
                                          );
                                          if (data.playlistSongs.isEmpty) {
                                            break;
                                          }
                                          allSongs.addAll(data.playlistSongs);
                                          fetchIndex +=
                                              data.playlistSongs.length;
                                        } catch (_) {
                                          break;
                                        }
                                      }

                                      if (context.mounted) {
                                        context.read<ss.SongstreamBloc>().add(
                                              ss.UpdatePlaylistSongsEvent(
                                                  updatedPlaylist: allSongs),
                                            );
                                      }
                                    }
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
                                onPressed: () async {
                                  if (songs.isEmpty) return;
                                  final shuffled = List<Songmodel>.from(songs)
                                    ..shuffle();
                                  context.read<ss.SongstreamBloc>().add(
                                        ss.PlaySongFromPlaylistEvent(
                                          songData: shuffled.first,
                                          songIndex: 0,
                                          playlistSongs: shuffled,
                                        ),
                                      );
                                  showSnackbar(context, 'Shuffling...');

                                  if (songs.length < totalSongs) {
                                    final repository = context
                                        .read<PlaylistBloc>()
                                        .repository;
                                    var fetchIndex = songs.length;
                                    final allSongs =
                                        List<Songmodel>.from(songs);
                                    while (fetchIndex < totalSongs) {
                                      try {
                                        final data =
                                            await repository.getPlayList(
                                          widget.playlistData.playListId,
                                          fetchIndex,
                                          isAlbum: widget.isAlbum,
                                        );
                                        if (data.playlistSongs.isEmpty) break;
                                        allSongs.addAll(data.playlistSongs);
                                        fetchIndex += data.playlistSongs.length;
                                      } catch (_) {
                                        break;
                                      }
                                    }
                                    if (context.mounted) {
                                      allSongs.shuffle();
                                      context.read<ss.SongstreamBloc>().add(
                                            ss.UpdatePlaylistSongsEvent(
                                                updatedPlaylist: allSongs),
                                          );
                                    }
                                  }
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

              // 2. The List Content
              isLoading
                  ? SliverToBoxAdapter(child: _buildLoadingIndicator())
                  : ResultFilterWrapper.songs(
                      items: songs,
                      asSliver: true,
                      initialSortOption: ResultSortOption.recent,
                      neutralSortOption: ResultSortOption.recent,
                      availableSortOptions: _songSortOptions,
                      showSearchBar: true,
                      showFilterBar: true,
                      onSearchQueryChanged: _handleSearchQueryChanged,
                      onSearchFocusChanged: _handleSearchFocusChanged,
                      searchPlaceholder: widget.isAlbum
                          ? 'Find songs in album'
                          : 'Find songs in playlist',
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
                            (context, index) {
                              if (index >= filteredSongs.length) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 20),
                                  child: CupertinoActivityIndicator(
                                    color: Colors.red,
                                    radius: 15,
                                  ),
                                );
                              }
                              return RecentSongTile(
                                showDelete: false,
                                songData: filteredSongs[index],
                                songIndex: index,
                                playlistSongs: filteredSongs,
                                tabRouteENUM: TabRouteENUM.playlist,
                              );
                            },
                            childCount: filteredSongs.length +
                                (isLoadingMore ? 1 : 0),
                          ),
                        );
                      },
                    ),

              // 3. Bottom Padding for Player
              // SliverPadding(
              //     padding: EdgeInsets.only(bottom: bottomPadding + 20)),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: MiniPlayer(
              screenSize: MediaQuery.sizeOf(context).width,
            ),
          ),
        );
      },
    );
  }

  // --- Helper Widgets ---

  Widget _buildLoadingIndicator() {
    final shimmerColor =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.1);
    return Column(
      children: List.generate(
        6,
        (index) => Container(
          height: 85,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: shimmerColor,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 16,
                      width: 150,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: shimmerColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 14,
                      width: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: shimmerColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //  Info Dialog
//   void _showSongInfoDialog(
//       BuildContext context, List<Songmodel> songs, int totalSongs) {
//     // Logic to extract all unique artist names
//     String allArtists = "Various Artists";
//     if (songs.isNotEmpty) {
//       final Set<String> artistsSet = {};
//       // Add the playlist creator/main artist first
//       artistsSet.add(widget.playlistData.artistBasic.name);

//       try {
//         // for (var s in songs) { artistsSet.add(s.artistName); }
//       } catch (e) {
//         // Fallback
//       }
//       allArtists = artistsSet.join(", ");
//     }

//     showGeneralDialog(
//       context: context,
//       barrierDismissible: true,
//       barrierLabel: 'Dismiss',
//       barrierColor: Colors.black.withValues(alpha: 0.5),
//       transitionDuration: const Duration(milliseconds: 250),
//       pageBuilder: (context, animation, secondaryAnimation) {
//         return Center(
//           child: Material(
//             color: Colors.transparent,
//             child: ScaleTransition(
//               scale: CurvedAnimation(
//                 parent: animation,
//                 curve: Curves.easeOutBack,
//               ),
//               child: ClipRRect(
//                 borderRadius: BorderRadius.circular(20),
//                 child: BackdropFilter(
//                   filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
//                   child: Container(
//                     width: 300,
//                     constraints: BoxConstraints(
//                       maxHeight: MediaQuery.of(context).size.height * 0.7,
//                     ),
//                     decoration: BoxDecoration(
//                       color: const Color(0xFFF9F9F9).withValues(alpha: 0.82),
//                       borderRadius: BorderRadius.circular(20),
//                       border: Border.all(
//                         color: Colors.white.withValues(alpha: 0.2),
//                         width: 0.5,
//                       ),
//                       boxShadow: [
//                         BoxShadow(
//                           color: Colors.black.withValues(alpha: 0.2),
//                           blurRadius: 40,
//                           offset: const Offset(0, 20),
//                         ),
//                       ],
//                     ),
//                     child: Column(
//                       mainAxisSize: MainAxisSize.min,
//                       children: [
//                         // Header Content (Scrollable)
//                         Flexible(
//                           child: SingleChildScrollView(
//                             physics: const BouncingScrollPhysics(),
//                             padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
//                             child: Column(
//                               children: [
//                                 // Thumbnail Shadow
//                                 Container(
//                                   decoration: BoxDecoration(
//                                     boxShadow: [
//                                       BoxShadow(
//                                         color: Colors.black
//                                             .withValues(alpha: 0.25),
//                                         blurRadius: 20,
//                                         offset: const Offset(0, 10),
//                                       ),
//                                     ],
//                                   ),
//                                   child: ClipRRect(
//                                     borderRadius: BorderRadius.circular(12),
//                                     child: cacheImage(
//                                       imageUrl: widget.playlistData.thumbnail,
//                                       width: 140,
//                                       height: 140,
//                                     ),
//                                   ),
//                                 ),
//                                 const SizedBox(height: 24),

//                                 // Playlist Name
//                                 Text(
//                                   widget.playlistData.playlistName,
//                                   textAlign: TextAlign.center,
//                                   style: const TextStyle(
//                                     fontSize: 20,
//                                     fontWeight: FontWeight.w700,
//                                     color: Colors.black,
//                                     letterSpacing: -0.5,
//                                     fontFamily: 'System',
//                                   ),
//                                 ),
//                                 const SizedBox(height: 8),

//                                 // Metadata
//                                 Text(
//                                   "$totalSongs Songs",
//                                   style: TextStyle(
//                                     fontSize: 15,
//                                     fontWeight: FontWeight.w500,
//                                     color: Colors.grey.shade600,
//                                   ),
//                                 ),
//                                 const SizedBox(height: 10),

//                                 // Divider
//                                 Divider(
//                                   height: 1,
//                                   color: Colors.grey.withValues(alpha: 0.4),
//                                 ),
//                                 const SizedBox(height: 10),

//                                 // Artists Header
//                                 Align(
//                                   alignment: Alignment.centerLeft,
//                                   child: Text(
//                                     "ARTISTS",
//                                     style: TextStyle(
//                                       fontSize: 12,
//                                       fontWeight: FontWeight.bold,
//                                       color: Colors.grey.shade500,
//                                       letterSpacing: 1.0,
//                                     ),
//                                   ),
//                                 ),
//                                 const SizedBox(height: 8),

//                                 // Artists List Text
//                                 Text(
//                                   allArtists,
//                                   textAlign: TextAlign.left,
//                                   style: const TextStyle(
//                                     fontSize: 15,
//                                     height: 1.4,
//                                     color: Colors.black87,
//                                     fontWeight: FontWeight.w400,
//                                   ),
//                                 ),
//                               ],
//                             ),
//                           ),
//                         ),

//                         // Bottom Actions (Pinned)
//                         Container(
//                           decoration: BoxDecoration(
//                             border: Border(
//                               top: BorderSide(
//                                   color: Colors.grey.withValues(alpha: 0.2)),
//                             ),
//                           ),
//                           child: Row(
//                             children: [
//                               Expanded(
//                                 child: CupertinoButton(
//                                   padding: EdgeInsets.zero,
//                                   onPressed: () => Navigator.pop(context),
//                                   child: const Text(
//                                     "Close",
//                                     style: TextStyle(
//                                       color: Color(0xFF007AFF), // iOS Blue
//                                       fontSize: 17,
//                                       fontWeight: FontWeight.w600,
//                                     ),
//                                   ),
//                                 ),
//                               ),
//                             ],
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               ),
//             ),
//           ),
//         );
//       },
//     );
//   }
}
