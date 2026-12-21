import 'dart:ui';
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
  late final AnimationController _headerCollapseController;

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
      // Collapsing via animation (not scroll) — capture current scroll position
      // before the header shrinks, then restore it after to keep songs visible.
      final hadScrollController = _scrollController.hasClients;
      final offsetBefore = hadScrollController ? _scrollController.offset : 0.0;

      _headerCollapseController
          .animateTo(
        1,
        curve: Curves.easeInOutCubic,
      )
          .then((_) {
        // After header collapse animation, adjust scroll position to compensate
        // for the header height change so the user's view stays stable.
        if (!mounted || !_scrollController.hasClients) return;
        if (!hadScrollController || offsetBefore <= 0) return;

        final screenSize = MediaQuery.sizeOf(context);
        final expandedHeight = screenSize.height * 0.45;
        final collapsedHeight = kToolbarHeight;
        final heightDelta = expandedHeight - collapsedHeight;

        // The header just shrank by ~heightDelta. If we were scrolled past the
        // collapse threshold, the scroll extent shrunk but our offset didn't,
        // causing the visible content to jump. Compensate by reducing offset.
        final collapseThreshold = expandedHeight - collapsedHeight - 20;
        if (offsetBefore > collapseThreshold) {
          final adjustedOffset = (offsetBefore - heightDelta).clamp(0.0, _scrollController.position.maxScrollExtent);
          _scrollController.jumpTo(adjustedOffset);
        }
      });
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

  @override
  void initState() {
    super.initState();
    _headerCollapseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..addListener(() {
      if (mounted) setState(() {});
    });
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

    //=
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

        return _GlassIconButton(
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
                    child: _GlassIconButton(
                      icon: CupertinoIcons.chevron_back,
                      tooltip: 'Back',
                      onPressed: () => context.pop(),
                    ),
                  ),
                ),

                // Fade the compact title with the search header animation.
                title: Opacity(
                  opacity: _isCollapsed ? 1.0 : titleProgress,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      widget.playlistData.playlistName,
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
                    child: _GlassIconButton(
                      icon: CupertinoIcons.share,
                      tooltip: 'Share',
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
                  stretchModes: const [
                    StretchMode.zoomBackground,
                    StretchMode.blurBackground,
                  ],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Background Image
                      Container(
                        height: 30,
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: cacheImage(
                            imageUrl: widget.playlistData.thumbnail,
                            width: double.infinity,
                            height: double.infinity,
                            isRecommendedPlaylist: true),
                      ),
                      // Gradient Overlay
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
                      // Expanded Header Content (Title, Counts, Buttons)
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Metadata
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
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
                            // const SizedBox(height: 6),
                            // Text(
                            //  widget.playlistData.artistBasic.name.toUpperCase(),
                            //   textAlign: TextAlign.center,
                            //   style: TextStyle(
                            //     color: Colors.white.withValues(alpha:0.7),
                            //     fontSize: 11,
                            //     fontWeight: FontWeight.w600,
                            //     letterSpacing: 0.5,

                            //   ),
                            //   maxLines: 1,
                            //   overflow: TextOverflow.ellipsis,
                            // ),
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
                              padding:
                                  const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                                          color: Colors.black
                                              .withValues(alpha: 0.2),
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
                                              allSongs
                                                  .addAll(data.playlistSongs);
                                              fetchIndex +=
                                                  data.playlistSongs.length;
                                            } catch (_) {
                                              break;
                                            }
                                          }

                                          if (context.mounted) {
                                            context
                                                .read<ss.SongstreamBloc>()
                                                .add(
                                                  ss.UpdatePlaylistSongsEvent(
                                                      updatedPlaylist:
                                                          allSongs),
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
                                  _GlassIconButton(
                                    icon: CupertinoIcons.shuffle,
                                    tooltip: 'Shuffle',
                                    bubbleSize: 42,
                                    onPressed: () async {
                                      if (songs.isEmpty) return;
                                      final shuffled =
                                          List<Songmodel>.from(songs)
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
                                            if (data.playlistSongs.isEmpty)
                                              break;
                                            allSongs.addAll(data.playlistSongs);
                                            fetchIndex +=
                                                data.playlistSongs.length;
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

class _GlassIconButton extends StatelessWidget {
  static const double _iconSize = 18;

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color iconColor;
  final double bubbleSize;

  const _GlassIconButton({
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
              child: Icon(icon, color: iconColor, size: _iconSize),
            ),
          ),
        ),
      ),
    );
  }
}
