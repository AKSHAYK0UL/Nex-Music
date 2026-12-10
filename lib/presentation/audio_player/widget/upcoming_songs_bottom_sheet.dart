import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/bloc/upnext_bloc/upnext_bloc.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';

import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/presentation/recent/widgets/recent_song_tile.dart';

class UpcomingSongsBottomSheet extends StatefulWidget {
  final ScrollController? scrollController;
  final VoidCallback? onClose;
  final GestureDragStartCallback? onHeaderDragStart;
  final GestureDragUpdateCallback? onHeaderDragUpdate;
  final GestureDragEndCallback? onHeaderDragEnd;

  const UpcomingSongsBottomSheet({
    super.key,
    this.scrollController,
    this.onClose,
    this.onHeaderDragStart,
    this.onHeaderDragUpdate,
    this.onHeaderDragEnd,
  });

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
          if (widget.scrollController != null) {
            return ListView(
              controller: widget.scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              children: [_buildErrorState(context, state.errorMessage)],
            );
          }
          return _buildErrorState(context, state.errorMessage);
        }

        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final isEmbedded = widget.scrollController != null;
        final sheetHeight = MediaQuery.of(context).size.height * 0.8;
        final radius = isEmbedded
            ? BorderRadius.vertical(top: Radius.circular(4))
            : const BorderRadius.vertical(top: Radius.circular(22));

        final headerColumn = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: widget.onHeaderDragStart,
              onVerticalDragUpdate: widget.onHeaderDragUpdate,
              onVerticalDragEnd: widget.onHeaderDragEnd,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // iOS-style Grab Handle
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: isEmbedded ? 0.25 : 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  // Header
                  _buildHeader(context),
                ],
              ),
            ),
            // Content Area
            _buildContent(
              context,
              allPlaylistSongs: allPlaylistSongs,
              currentSongIndex: currentSongIndex,
              isLoading: isLoading,
              shouldShowStartRadio: shouldShowStartRadio,
            ),
          ],
        );

        Widget innerSurface = Container(
          height: isEmbedded
              ? double.infinity
              : ((allPlaylistSongs.isNotEmpty || isLoading)
                  ? sheetHeight
                  : null),
          constraints: isEmbedded
              ? const BoxConstraints.expand()
              : BoxConstraints(maxHeight: sheetHeight),
          decoration: BoxDecoration(
            color: isDark
                ? (isEmbedded
                    ? const Color(0xFF141416).withValues(alpha: 0.78)
                    : theme.cardColor)
                : Colors.white.withValues(alpha: isEmbedded ? 0.78 : 0.96),
            borderRadius: radius,
            border: Border(
              top: BorderSide(
                color: isEmbedded
                    ? (isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.black.withValues(alpha: 0.08))
                    : theme.dividerColor.withValues(alpha: 0.2),
                width: 0.6,
              ),
            ),
          ),
          child: isEmbedded
              ? LayoutBuilder(
                  builder: (context, constraints) {
                    // Keep the ListView mounted & ScrollController attached even when
                    // maxHeight is 0.0 so DraggableScrollableController.isAttached stays true.
                    return SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height: math.max(constraints.maxHeight, 160.0),
                        child: headerColumn,
                      ),
                    );
                  },
                )
              : headerColumn,
        );

        final Widget content = SafeArea(
          top: !isEmbedded,
          bottom: false,
          child: innerSurface,
        );

        return RepaintBoundary(
          child: ClipRRect(
            borderRadius: radius,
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
            onPressed: () {},
            child: Icon(
              CupertinoIcons.slider_horizontal_3,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.5),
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
    final isEmbedded = widget.scrollController != null;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final physics = isEmbedded
        ? const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          )
        : const BouncingScrollPhysics();

    if (allPlaylistSongs.isEmpty) {
      if (isLoading) return _buildLoadingState(context);
      if (shouldShowStartRadio) {
        if (isEmbedded) {
          return Flexible(
            child: ListView(
              controller: widget.scrollController,
              physics: physics,
              padding: EdgeInsets.only(top: 40, bottom: 40 + bottomPadding),
              children: [_buildStartRadioButton(context)],
            ),
          );
        }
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
          controller: widget.scrollController,
          padding: EdgeInsets.only(bottom: bottomPadding),
          cacheExtent: 400,
          itemCount: allPlaylistSongs.length + extraItemCount,
          physics: physics,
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
    final isEmbedded = widget.scrollController != null;
    return Flexible(
      child: ListView.builder(
        controller: widget.scrollController,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        physics: isEmbedded
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const BouncingScrollPhysics(),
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
