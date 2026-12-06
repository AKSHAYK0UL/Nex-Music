import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/recent_played_bloc/bloc/recentplayed_bloc.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';

import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class RecentScreen extends StatefulWidget {
  const RecentScreen({super.key});

  @override
  State<RecentScreen> createState() => _RecentScreenState();
}

class _RecentScreenState extends State<RecentScreen> {
  static const _sortOptions = [
    ResultSortOption.recent,
    ResultSortOption.durationAsc,
    ResultSortOption.durationDesc,
    ResultSortOption.nameAsc,
    ResultSortOption.nameDesc,
  ];

  @override
  void initState() {
    context.read<RecentplayedBloc>().add(GetRecentPlayedEvent());
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecentplayedBloc, RecentplayedState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is RecentPlayedSongsState) {
          return StreamBuilder<List<Songmodel>>(
            stream: state.recentPlayedStream,
            builder: (context, snapshot) {
              // Loading State
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Scaffold(
                  body: Center(
                    child: CupertinoActivityIndicator(
                      color: Colors.red.withValues(alpha: 0.8),
                      radius: 15,
                    ),
                  ),
                );
              }

              // Error State
              if (snapshot.hasError) {
                return Scaffold(
                  body: Center(child: Text(snapshot.error.toString())),
                );
              }

              final songs = snapshot.data ?? [];

              // Empty State
              if (songs.isEmpty) {
                return const Scaffold(
                  body: Center(
                    child: Text(
                      'No recent songs played.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                );
              }

              return Scaffold(
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Text(
                          'Recent',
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
                          items: songs,
                          initialSortOption: ResultSortOption.recent,
                          neutralSortOption: ResultSortOption.recent,
                          persistenceKey: ResultFilterStorageKey.recentSongs,
                          availableSortOptions: _sortOptions,
                          showSearchBar: true,
                          showFilterBar: true,
                          searchPlaceholder: 'Find in Recent',
                          dateOf: (song) =>
                              song.timestamp?.toDate().toIso8601String(),
                          builder: (context, filteredSongs) {
                            return ListView.builder(
                              padding: EdgeInsets.zero,
                              itemCount: filteredSongs.length,
                              itemBuilder: (context, index) {
                                return RecentSongTile(
                                  songData: filteredSongs[index],
                                  songIndex: index,
                                  tabRouteENUM: TabRouteENUM.recent,
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }
        return const SizedBox();
      },
    );
  }
}
