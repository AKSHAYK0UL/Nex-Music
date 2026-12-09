import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/bloc/upnext_bloc/upnext_bloc.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';

import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class UpcomingSongsBottomSheet extends StatefulWidget {
  const UpcomingSongsBottomSheet({super.key});

  @override
  State<UpcomingSongsBottomSheet> createState() =>
      _UpcomingSongsBottomSheetState();
}

class _UpcomingSongsBottomSheetState extends State<UpcomingSongsBottomSheet> {
  @override
  void initState() {
    super.initState();
    context.read<UpnextBloc>().add(LoadUpcomingSongsEvent());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UpnextBloc, UpnextState>(
      builder: (context, state) {
        List<Songmodel> allPlaylistSongs = [];
        int currentSongIndex = -1;
        bool isLoading = false;
        bool shouldShowStartRadio = false;

        if (state is UpnextLoadingState) {
          isLoading = true;
        } else if (state is UpnextLoadedState) {
          allPlaylistSongs = state.allPlaylistSongs;
          currentSongIndex = state.currentSongIndex;
          shouldShowStartRadio = state.shouldShowStartRadio;
          isLoading = state.isRadioLoading;
        } else if (state is UpnextErrorState) {
          return _buildErrorState(context, state.errorMessage);
        }

        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final sheetHeight = MediaQuery.of(context).size.height * 0.8;

        Widget content = SafeArea(
          child: Container(
            height:
                (allPlaylistSongs.isNotEmpty || isLoading) ? sheetHeight : null,
            constraints: BoxConstraints(
              maxHeight: sheetHeight,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? theme.cardColor
                  : Colors.white.withValues(alpha: 0.96),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(
                top: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.2),
                  width: 0.5,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // iOS-style Grab Handle
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                // Header
                _buildHeader(context),
                // Content Area
                _buildContent(
                  context,
                  allPlaylistSongs: allPlaylistSongs,
                  currentSongIndex: currentSongIndex,
                  isLoading: isLoading,
                  shouldShowStartRadio: shouldShowStartRadio,
                ),
                // const SizedBox(height: 20),
              ],
            ),
          ),
        );

        return RepaintBoundary(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: content,
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Playing Next',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 0),
            onPressed: () => context.pop(),
            child: Icon(
              CupertinoIcons.xmark_circle_fill,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.2),
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required List<Songmodel> allPlaylistSongs,
    required int currentSongIndex,
    required bool isLoading,
    required bool shouldShowStartRadio,
  }) {
    if (allPlaylistSongs.isEmpty) {
      if (isLoading) return _buildLoadingState(context);
      if (shouldShowStartRadio) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: _buildStartRadioButton(context),
        );
      }
      return _buildLoadingState(context);
    } else {
      final showTrailingLoading = isLoading;
      final showTrailingStartRadio = !isLoading && shouldShowStartRadio;
      final extraItemCount =
          (showTrailingLoading || showTrailingStartRadio) ? 1 : 0;

      return Flexible(
        child: ListView.builder(
          padding: EdgeInsets.zero,
          cacheExtent: 400,
          itemCount: allPlaylistSongs.length + extraItemCount,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (context, index) {
            if (index == allPlaylistSongs.length) {
              if (showTrailingLoading) {
                return _buildQueueLoadingIndicator(context);
              }
              if (showTrailingStartRadio) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: _buildStartRadioButton(context),
                );
              }
            }

            final songData = allPlaylistSongs[index];
            final isCurrent = index == currentSongIndex;

            final tile = RecentSongTile(
              key: ValueKey('upnext_tile_${songData.vId}_$index'),
              songData: songData,
              songIndex: index,
              isCurrent: isCurrent,
              tabRouteENUM: TabRouteENUM.upNext,
              showDelete: !isCurrent,
            );

            if (isCurrent) return RepaintBoundary(child: tile);

            return RepaintBoundary(
              child: Dismissible(
                key: ValueKey('upnext_dismiss_${songData.vId}_$index'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30).withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(CupertinoIcons.trash, color: Colors.white),
                ),
                onDismissed: (_) {
                  context.read<SongstreamBloc>().add(
                        RemoveFromPlaylistEvent(videoId: songData.vId),
                      );
                  showSnackbar(context, "Removed from queue");
                },
                child: tile,
              ),
            );
          },
        ),
      );
    }
  }

  Widget _buildShimmerItem(BuildContext context) {
    final shimmerColor =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.1);
    return Container(
      height: 85,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: Container(
                    height: 16,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: shimmerColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: 0.45,
                  child: Container(
                    height: 14,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: shimmerColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: shimmerColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueLoadingIndicator(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        6,
        (index) => _buildShimmerItem(context),
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Flexible(
      child: ListView.builder(
        padding: EdgeInsets.zero,
        physics: const BouncingScrollPhysics(),
        itemCount: 6,
        itemBuilder: (context, index) => _buildShimmerItem(context),
      ),
    );
  }

  Widget _buildStartRadioButton(BuildContext context) {
    return Center(
      child: CupertinoButton(
        color: Colors.redAccent,
        borderRadius: BorderRadius.circular(0),
        onPressed: () {
          final current = context.read<UpnextBloc>().currentSongData;
          if (current != null) {
            context
                .read<UpnextBloc>()
                .add(StartRadioFromUpnextEvent(videoId: current.vId));
          }
        },
        child: const Text("Start Radio",
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, String msg) =>
      Center(child: Text(msg));
}
