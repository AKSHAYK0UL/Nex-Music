import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/video_bloc/bloc/video_bloc.dart';
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class Videostab extends StatefulWidget {
  final String inputText;
  final double screenSize;
  final ResultSortOption sortOption;

  const Videostab({
    super.key,
    required this.inputText,
    required this.screenSize,
    this.sortOption = ResultSortOption.relevance,
  });

  @override
  State<Videostab> createState() => _VideostabState();
}

class _VideostabState extends State<Videostab>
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
    final currentState = context.read<VideoBloc>().state;
    if (currentState.runtimeType != VideosResultState &&
        currentState.runtimeType != LoadingState) {
      context
          .read<VideoBloc>()
          .add(SearchInVideoEvent(inputText: widget.inputText));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<VideoBloc, VideoState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is LoadingState) {
          return loadingDisk();
        }

        if (state is VideosResultState) {
          if (state.searchedVideo.isEmpty) {
            return const Center(
              child: Text(
                "No videos found.",
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            );
          }

          return ResultFilterWrapper.songs(
            items: state.searchedVideo,
            sortOption: widget.sortOption,
            builder: (context, filteredVideos) {
              final hasMore = state.continuationToken != null &&
                  state.continuationToken!.isNotEmpty;
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (hasMore &&
                      !state.isLoadingMore &&
                      notification.metrics.axis == Axis.vertical &&
                      notification.metrics.pixels >=
                          notification.metrics.maxScrollExtent - 300) {
                    context.read<VideoBloc>().add(LoadMoreVideosEvent());
                  }
                  return false;
                },
                child: ListView.builder(
                  key: const PageStorageKey('search_videos_list'),
                  controller: _scrollController,
                  primary: false,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  physics: const BouncingScrollPhysics(),
                  itemCount:
                      filteredVideos.length + (state.isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= filteredVideos.length) {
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
                    final songData = filteredVideos[index];
                    return RecentSongTile(
                      songData: songData,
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
