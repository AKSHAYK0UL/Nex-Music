import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/video_bloc/bloc/video_bloc.dart';
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class Videostab extends StatefulWidget {
  final String inputText;
  final double screenSize;

  const Videostab({
    super.key,
    required this.inputText,
    required this.screenSize,
  });

  @override
  State<Videostab> createState() => _VideostabState();
}

class _VideostabState extends State<Videostab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final currentState = context.read<VideoBloc>().state;
    if (currentState.runtimeType != VideosResultState &&
        currentState.runtimeType != LoadingState) {
      context.read<VideoBloc>().add(SearchInVideoEvent(inputText: widget.inputText));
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

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            physics: const BouncingScrollPhysics(),
            itemCount: state.searchedVideo.length,
            itemBuilder: (context, index) {
              final songData = state.searchedVideo[index];
              return RecentSongTile(
                songData: songData,
                songIndex: index,
                showDelete: false,
                tabRouteENUM: TabRouteENUM.other,
                showSeparator: index != state.searchedVideo.length - 1,
              );
            },
          );
        }
        
        return const SizedBox();
      },
    );
  }
}