import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/download_manager_bloc/bloc/download_manager_bloc.dart';
import 'package:nex_music/bloc/homesection_bloc/homesection_bloc.dart';
import 'package:nex_music/bloc/offline_songs_bloc/bloc/offline_songs_bloc.dart';
import 'package:nex_music/core/route/go_router/go_router.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/presentation/audio_player/widget/miniplayer.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';
import 'package:nex_music/presentation/saved/widgets/active_download_tile.dart';

class SavedSongs extends StatefulWidget {
  final bool isoffline;
  const SavedSongs({super.key, required this.isoffline});

  @override
  State<SavedSongs> createState() => _SavedSongsState();
}

class _SavedSongsState extends State<SavedSongs>
    with SingleTickerProviderStateMixin {
  static const _sortOptions = [
    ResultSortOption.recent,
    ResultSortOption.durationAsc,
    ResultSortOption.durationDesc,
    ResultSortOption.nameAsc,
    ResultSortOption.nameDesc,
  ];

  late final TabController _tabController;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OfflineSongsBloc>().add(LoadOfflineSongsEvent());
      context.read<DownloadManagerBloc>().add(RestorePausedDownloadsEvent());
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<bool> _checkInternet() async {
    try {
      final r = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 5));
      return r.isNotEmpty && r[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _onRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    final ok = await _checkInternet();
    if (!mounted) return;
    if (ok) {
      context.read<HomesectionBloc>().add(GetHomeSectonDataEvent());
      AppRouter.router.go(RouterPath.homeRoute);
    } else {
      showSnackbar(context, 'No internet connection');
    }
    setState(() => _isRefreshing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: widget.isoffline ? 0 : 100,
        leading: widget.isoffline
            ? const SizedBox.shrink()
            : GestureDetector(
                onTap: () => context.pop(),
                child: const Row(
                  children: [
                    SizedBox(width: 8),
                    Icon(Icons.arrow_back_ios, color: Colors.red, size: 20),
                    Text('Library',
                        style: TextStyle(color: Colors.red, fontSize: 17)),
                  ],
                ),
              ),
        actions: widget.isoffline
            ? [
                _isRefreshing
                    ? const Padding(
                        padding: EdgeInsets.only(right: 16),
                        child: CupertinoActivityIndicator(
                            color: Colors.red, radius: 10),
                      )
                    : IconButton(
                        onPressed: _onRefresh,
                        icon: const Icon(CupertinoIcons.refresh,
                            color: Colors.red, size: 22),
                      ),
              ]
            : null,
      ),
      body: BlocBuilder<OfflineSongsBloc, OfflineSongsState>(
        buildWhen: (previous, current) {
          if (previous is OfflineSongsDataState &&
              current is OfflineSongsDataState) {
            if (previous.songs.length != current.songs.length) return true;
            for (int i = 0; i < previous.songs.length; i++) {
              if (previous.songs[i].vId != current.songs[i].vId) return true;
            }
            return false;
          }
          return previous != current;
        },
        builder: (context, state) {
          if (state is OfflineSongsLoadingState) {
            return const Center(
              child: CupertinoActivityIndicator(color: Colors.red, radius: 15),
            );
          }
          if (state is OfflineSongsErrorState) {
            return Center(
              child: Text(state.errorMessage,
                  style: const TextStyle(color: Colors.red)),
            );
          }
          if (state is OfflineSongsDataState) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    'Downloads',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                Expanded(
                  child: ResultFilterWrapper.songs(
                    items: state.songs,
                    initialSortOption: ResultSortOption.recent,
                    neutralSortOption: ResultSortOption.recent,
                    persistenceKey:
                        ResultFilterStorageKey.downloadedSongs,
                    availableSortOptions: _sortOptions,
                    showSearchBar: true,
                    showFilterBar: true,
                    searchPlaceholder: 'Find in Downloads',
                    dateOf: (song) =>
                        song.timestamp?.toDate().toIso8601String(),
                    builder: (context, filteredSongs) {
                      return Column(
                        children: [
                          BlocBuilder<DownloadManagerBloc,
                              DownloadManagerState>(
                            buildWhen: (p, c) =>
                                p.activeTasks.length != c.activeTasks.length,
                            builder: (context, dmState) {
                              final count = dmState.activeTasks.length;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: TabBar(
                                  controller: _tabController,
                                  indicatorColor: Colors.red,
                                  labelColor: Colors.red,
                                  dividerColor: Colors.transparent,
                                  unselectedLabelColor: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.6),
                                  tabs: [
                                    const Tab(text: 'Saved'),
                                    Tab(
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text('Pending'),
                                          if (count > 0) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.red,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '$count',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          Expanded(
                            child: TabBarView(
                              controller: _tabController,
                              children: [
                                filteredSongs.isEmpty
                                    ? const _EmptyDownloadsView()
                                    : ListView.builder(
                                        padding: EdgeInsets.zero,
                                        itemCount: filteredSongs.length,
                                        itemBuilder: (context, index) =>
                                            RecentSongTile(
                                          key: ValueKey(
                                              filteredSongs[index].vId),
                                          songData: filteredSongs[index],
                                          songIndex: index,
                                          tabRouteENUM: TabRouteENUM.download,
                                          playlistSongs: filteredSongs,
                                        ),
                                      ),
                                const _PendingTab(),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            );
          }
          return const SizedBox();
        },
      ),
      bottomNavigationBar: widget.isoffline
          ? SafeArea(
              child: MiniPlayer(screenSize: MediaQuery.sizeOf(context).height))
          : const SizedBox(),
    );
  }
}

// Tab 2 Pending / in-progress downloads
class _PendingTab extends StatelessWidget {
  const _PendingTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DownloadManagerBloc, DownloadManagerState>(
      buildWhen: (prev, curr) {
        if (prev.activeTasks.length != curr.activeTasks.length) return true;
        for (int i = 0; i < prev.activeTasks.length; i++) {
          if (prev.activeTasks[i].songData.vId !=
              curr.activeTasks[i].songData.vId) {
            return true;
          }
        }
        return false;
      },
      builder: (context, state) {
        final tasks = state.activeTasks;

        if (tasks.isEmpty) {
          return const _EmptyPendingView();
        }

        return ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: tasks.length,
          itemBuilder: (context, index) {
            final task = tasks[index];
            return BlocBuilder<DownloadManagerBloc, DownloadManagerState>(
              key: ValueKey(task.songData.vId),
              buildWhen: (prev, curr) {
                final p = prev.task(task.songData.vId);
                final c = curr.task(task.songData.vId);
                if (p == null || c == null) return p != c;
                return p.status != c.status ||
                    p.progress != c.progress ||
                    p.errorMessage != c.errorMessage;
              },
              builder: (context, s) {
                final current = s.task(task.songData.vId);
                if (current == null) return const SizedBox.shrink();
                return ActiveDownloadTile(
                  key: ValueKey(current.songData.vId),
                  task: current,
                );
              },
            );
          },
        );
      },
    );
  }
}

// Empty states
class _EmptyDownloadsView extends StatelessWidget {
  const _EmptyDownloadsView();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.cloud_download,
                    size: 80, color: Colors.red.withValues(alpha: 0.8)),
                const SizedBox(height: 25),
                Text(
                  'No Downloads Yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  "Music you've downloaded will appear here so you can listen even when you're offline.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyPendingView extends StatelessWidget {
  const _EmptyPendingView();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.downloading_rounded,
                    size: 80, color: Colors.red.withValues(alpha: 0.8)),
                const SizedBox(height: 25),
                Text(
                  'Nothing Downloading',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Songs currently downloading, paused, or pending will appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
