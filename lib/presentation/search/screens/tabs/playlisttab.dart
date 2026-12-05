import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/searchedplaylist_bloc/bloc/searchedplaylist_bloc.dart';
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/presentation/home/widget/home_playlist.dart';

class PlaylistTab extends StatefulWidget {
  final String inputText;
  final double screenSize;
  final ResultSortOption sortOption;

  const PlaylistTab({
    super.key,
    required this.inputText,
    required this.screenSize,
    this.sortOption = ResultSortOption.relevance,
  });

  @override
  State<PlaylistTab> createState() => _PlaylistTabState();
}

class _PlaylistTabState extends State<PlaylistTab>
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
    // Only trigger search iff don't already have results for this search
    final currentState = context.read<SearchedplaylistBloc>().state;
    if (currentState.runtimeType != PlaylistDataState &&
        currentState.runtimeType != LoadingState) {
      context.read<SearchedplaylistBloc>().add(SearchInPlaylistEvent(inputText: widget.inputText));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<SearchedplaylistBloc, SearchedplaylistState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is LoadingState) return loadingDisk();
        if (state is PlaylistDataState) {
          if (state.playlist.isEmpty) return _buildEmptyState("No playlists found");

          return ResultFilterWrapper.playlists(
            items: state.playlist,
            sortOption: widget.sortOption,
            builder: (context, filteredPlaylists) {
              return GridView.builder(
                key: const PageStorageKey('search_playlists_grid'),
                controller: _scrollController,
                primary: false,
                padding: const EdgeInsets.all(20),
                physics: const BouncingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 24,
                  crossAxisSpacing: 16,
                  childAspectRatio: 0.78,
                ),
                itemCount: filteredPlaylists.length,
                itemBuilder: (context, index) {
                  return HomePlaylist(playList: filteredPlaylists[index]);
                },
              );
            },
          );
        }
        return const SizedBox();
      },
    );
  }

  Widget _buildEmptyState(String message) {
    return Center(
      child: Text(message, style: const TextStyle(color: Colors.grey, fontSize: 16)),
    );
  }
}