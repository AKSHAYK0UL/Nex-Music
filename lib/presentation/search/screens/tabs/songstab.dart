import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/song_bloc/bloc/song_bloc.dart' as songbloc;
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class SongsTab extends StatefulWidget {
  final String inputText;
  final double screenSize;
  final ResultSortOption sortOption;
  const SongsTab({
    super.key,
    required this.inputText,
    required this.screenSize,
    this.sortOption = ResultSortOption.relevance,
  });

  @override
  State<SongsTab> createState() => _SongsTabState();
}

class _SongsTabState extends State<SongsTab>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final currentState = context.read<songbloc.SongBloc>().state;
    if (currentState.runtimeType != songbloc.SongsResultState &&
        currentState.runtimeType != songbloc.LoadingState) {
      context.read<songbloc.SongBloc>().add(
            songbloc.SeachInSongEvent(inputText: widget.inputText),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<songbloc.SongBloc, songbloc.SongState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is songbloc.LoadingState) return loadingDisk();
        if (state is songbloc.SongsResultState) {
          if (state.searchedSongs.isEmpty) {
            return const Center(
                child: Text("No songs found",
                    style: TextStyle(color: Colors.grey)));
          }

          return ResultFilterWrapper.songs(
            items: state.searchedSongs,
            sortOption: widget.sortOption,
            builder: (context, filteredSongs) {
              final hasMore = state.continuationToken != null &&
                  state.continuationToken!.isNotEmpty;
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (hasMore &&
                      !state.isLoadingMore &&
                      notification.metrics.axis == Axis.vertical &&
                      notification.metrics.pixels >=
                          notification.metrics.maxScrollExtent - 300) {
                    context
                        .read<songbloc.SongBloc>()
                        .add(songbloc.LoadMoreSongsEvent());
                  }
                  return false;
                },
                child: ListView.builder(
                  key: const PageStorageKey('search_songs_list'),
                  controller: _scrollController,
                  primary: false,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  physics: const BouncingScrollPhysics(),
                  itemCount:
                      filteredSongs.length + (state.isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= filteredSongs.length) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CupertinoActivityIndicator(
                            color: Colors.red,
                            radius: 12,
                          ),
                        ),
                      );
                    }
                    return RecentSongTile(
                      songData: filteredSongs[index],
                      songIndex: index,
                      showDelete: false,
                      tabRouteENUM: TabRouteENUM.other,
                    );
                  },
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
