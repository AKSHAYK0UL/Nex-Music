import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/full_artist_album_bloc/bloc/fullartistalbum_bloc.dart';
import 'package:nex_music/core/ui_component/loading_disk.dart';
import 'package:nex_music/core/wrapper/result_filter_wrapper.dart';
import 'package:nex_music/model/artistmodel.dart';
import 'package:nex_music/presentation/home/widget/home_playlist.dart';

class ArtistAlbum extends StatefulWidget {
  final ArtistModel artist;
  final ScrollController? scrollController;
  final double topPadding;
  final double minHeaderHeight;
  final ResultSortOption sortOption;

  const ArtistAlbum({
    required this.artist,
    this.scrollController,
    this.topPadding = 0.0,
    this.minHeaderHeight = 0.0,
    this.sortOption = ResultSortOption.relevance,
    super.key,
  });

  @override
  State<ArtistAlbum> createState() => _ArtistAlbumState();
}

class _ArtistAlbumState extends State<ArtistAlbum>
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
    return BlocBuilder<FullArtistAlbumBloc, FullArtistAlbumState>(
      buildWhen: (previous, current) => previous != current,
      builder: (context, state) {
        if (state is LoadingState || state is FullartistalbumInitial) {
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
              child: Text(
                "No albums found.",
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          );
        }
        if (state is FullartistalbumDataState) {
          if (state.artistAlbums.isEmpty) {
            return CustomScrollView(
              key: const PageStorageKey('artist_albums_empty'),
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
                        "No albums found.",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                _buildMinScrollFiller(),
              ],
            );
          }

          return ResultFilterWrapper.playlists(
            items: state.artistAlbums,
            sortOption: widget.sortOption,
            builder: (context, filteredAlbums) => CustomScrollView(
              key: const PageStorageKey('artist_albums_grid'),
              controller: _controller,
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    widget.topPadding + 20,
                    20,
                    20,
                  ),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 24,
                      crossAxisSpacing: 16,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: filteredAlbums.length,
                    itemBuilder: (BuildContext context, int index) {
                      final playlistData = filteredAlbums[index];
                      return HomePlaylist(
                        playList: playlistData,
                        isAlbum: true,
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
