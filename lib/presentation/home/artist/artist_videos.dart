import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/full_artist_video_bloc/bloc/full_artist_video_bloc_bloc.dart';
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/artistmodel.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class ArtistVideos extends StatefulWidget {
  final ArtistModel artist;
  final ScrollController? scrollController;
  final double topPadding;
  final double minHeaderHeight;
  final ResultSortOption sortOption;

  const ArtistVideos({
    required this.artist,
    this.scrollController,
    this.topPadding = 0.0,
    this.minHeaderHeight = 0.0,
    this.sortOption = ResultSortOption.relevance,
    super.key,
  });

  @override
  State<ArtistVideos> createState() => _ArtistVideosState();
}

class _ArtistVideosState extends State<ArtistVideos>
    with AutomaticKeepAliveClientMixin {
  ScrollController? _fallbackController;

  ScrollController get _controller =>
      widget.scrollController ?? (_fallbackController ??= ScrollController());

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _fallbackController?.dispose();
    super.dispose();
  }

  Widget _buildMinScrollFiller() {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final maxCollapse =
            (widget.topPadding - widget.minHeaderHeight).clamp(0.0, double.infinity);
        final targetExtent = constraints.viewportMainAxisExtent + maxCollapse;
        final needed = targetExtent - constraints.precedingScrollExtent;
        return SliverToBoxAdapter(
          child: SizedBox(height: needed > 0 ? needed : 0),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<FullArtistVideoBloc, FullArtistVideoBlocState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is LoadingState) {
          return CustomScrollView(
            controller: _controller,
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(top: widget.topPadding + 80),
                sliver: SliverToBoxAdapter(child: loadingDisk()),
              ),
              _buildMinScrollFiller(),
            ],
          );
        }
        if (state is ErrorState) {
          return Padding(
            padding: EdgeInsets.only(top: widget.topPadding),
            child: Center(
              child: Text(state.errorMessage),
            ),
          );
        }
        if (state is ArtistVideosDataState) {
          if (state.artistVidoes.isEmpty) {
            return CustomScrollView(
              key: const PageStorageKey('artist_videos_empty'),
              controller: _controller,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(top: widget.topPadding + 80),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: Text(
                        "No videos found.",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                _buildMinScrollFiller(),
              ],
            );
          }

          return ResultFilterWrapper.songs(
            items: state.artistVidoes,
            sortOption: widget.sortOption,
            builder: (context, filteredVideos) => CustomScrollView(
              key: const PageStorageKey('artist_videos_list'),
              controller: _controller,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: widget.topPadding + 12,
                    bottom: 12,
                  ),
                  sliver: SliverList.builder(
                    itemCount: filteredVideos.length,
                    itemBuilder: (context, index) {
                      final songData = filteredVideos[index];
                      return RecentSongTile(
                        songData: songData,
                        songIndex: index,
                        showDelete: false,
                        tabRouteENUM: TabRouteENUM.other,
                      );
                    },
                  ),
                ),
                _buildMinScrollFiller(),
              ],
            ),
          );
        }
        return const SizedBox();
      },
    );
  }
}
