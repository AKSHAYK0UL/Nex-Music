import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/bloc/favorites_bloc/bloc/favorites_bloc.dart';
import 'package:nex_music/bloc/offline_songs_bloc/bloc/offline_songs_bloc.dart';
import 'package:nex_music/bloc/song_dialog_bloc/bloc/song_dialog_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/core/ui_component/animatedtext.dart';
import 'package:nex_music/core/ui_component/cacheimage.dart';
import 'package:nex_music/core/ui_component/snackbar.dart';
import 'package:nex_music/core/widget/song_options_menu.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/enum/song_miniplayer_route.dart';
import 'package:nex_music/enum/tab_route.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/bloc/user_playlist_bloc/bloc/user_playlist_bloc.dart';
import 'package:nex_music/presentation/audio_player/widget/audio_player_transition.dart';
import 'package:nex_music/presentation/audio_player/widget/up_next_spring_sheet.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

class RecentSongTile extends StatefulWidget {
  final Songmodel songData;
  final int songIndex;
  final TabRouteENUM tabRouteENUM;
  final List<Songmodel>? playlistSongs;
  final bool showDelete;
  final bool isCurrent;
  final String? playlistName;

  const RecentSongTile({
    super.key,
    required this.songData,
    required this.songIndex,
    required this.tabRouteENUM,
    this.playlistSongs,
    this.showDelete = true,
    this.isCurrent = false,
    this.playlistName,
  });

  @override
  State<RecentSongTile> createState() => _RecentSongTileState();
}

class _RecentSongTileState extends State<RecentSongTile> {
  ThumbnailQuality quality = ThumbnailQuality.low;
  final HiveDataBaseSingleton _dataBaseSingleton =
      HiveDataBaseSingleton.instance;
  final GlobalKey _menuButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    quality = _dataBaseSingleton.getData.thumbnailQuality;
  }

  Widget _buildSongOptionsMenu(BuildContext context, double screenHeight) {
    // Determine menu type and delete handler based on tabRouteENUM
    switch (widget.tabRouteENUM) {
      case TabRouteENUM.recent:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
          onDeleteFromRecent: widget.showDelete
              ? () {
                  context.read<SongDialogBloc>().add(
                      RemoveFromRecentlyPlayedEvent(vId: widget.songData.vId));
                  showSnackbar(context, "Removed from recent songs");
                }
              : null,
        );
      case TabRouteENUM.download:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
          customDeleteText: widget.showDelete ? "Remove from Downloads" : null,
          onCustomDelete: widget.showDelete
              ? () {
                  context.read<OfflineSongsBloc>().add(
                        DeleteDownloadedSongEvent(songData: widget.songData),
                      );
                  showSnackbar(context, "Removed from downloads");
                }
              : null,
        );
      case TabRouteENUM.favorites:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
          customDeleteText: widget.showDelete ? "Remove from Favorites" : null,
          onCustomDelete: widget.showDelete
              ? () {
                  context.read<FavoritesBloc>().add(
                        RemoveFromFavoritesEvent(vId: widget.songData.vId),
                      );
                  showSnackbar(context, "Removed from favorites");
                }
              : null,
        );
      case TabRouteENUM.playlist:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
          playlistName: widget.playlistName,
          customDeleteText: widget.showDelete ? "Remove from Playlist" : null,
          onCustomDelete: widget.showDelete
              ? () {
                  context.read<UserPlaylistBloc>().add(
                        DeleteSongUserPlaylistEvent(
                          playlistName: widget.playlistName ?? "",
                          vId: widget.songData.vId,
                        ),
                      );
                  showSnackbar(context, "Removed from playlist");
                }
              : null,
        );
      case TabRouteENUM.upNext:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
          customDeleteText: "Remove from Queue",
          onCustomDelete: () {
            context.read<SongstreamBloc>().add(
                  RemoveFromPlaylistEvent(videoId: widget.songData.vId),
                );
            showSnackbar(context, "Removed from queue");
          },
        );
      default:
        return SongOptionsMenu(
          songData: widget.songData,
          screenSize: screenHeight,
          tabRouteENUM: widget.tabRouteENUM,
          menuType: SongMenuType.recent,
          showDelete: widget.showDelete,
        );
    }
  }

  void _showOptionsMenu(BuildContext context) {
    final RenderBox? renderBox =
        _menuButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final Offset offset = renderBox.localToGlobal(Offset.zero);
    final Size buttonSize = renderBox.size;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double screenWidth = MediaQuery.of(context).size.width;

    final bool showAbove = offset.dy > screenHeight / 2;

    const double menuWidth = 250.0;
    const double padding = 16.0;
    const double gap = 4.0;

    double leftPosition = offset.dx + buttonSize.width - menuWidth;

    if (leftPosition + menuWidth > screenWidth - padding) {
      leftPosition = screenWidth - menuWidth - padding;
    } else if (leftPosition < padding) {
      leftPosition = padding;
    }

    showGeneralDialog(
      context: context,
      useRootNavigator: widget.tabRouteENUM != TabRouteENUM.upNext,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.transparent,
      pageBuilder: (context, animation, secondaryAnimation) {
        return Stack(
          children: [
            // Dismiss on tap outside
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              left: leftPosition,
              width: menuWidth,
              top: showAbove ? null : offset.dy + buttonSize.height + gap,
              bottom: showAbove ? screenHeight - offset.dy + gap : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: showAbove
                      ? offset.dy - padding - gap
                      : screenHeight -
                          (offset.dy + buttonSize.height) -
                          padding -
                          gap,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: SingleChildScrollView(
                    child: _buildSongOptionsMenu(context, screenHeight),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ComposerPalette.of(context);
    final isCurrent = widget.isCurrent;
    final accentColor = theme.colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              final songstreamBloc = context.read<SongstreamBloc>();
              final isSameLoading =
                  songstreamBloc.isSameSongLoading(widget.songData);

              if (widget.tabRouteENUM == TabRouteENUM.upNext) {
                if (!UpNextSheetController.instance.closeIfOpen()) {
                  Navigator.of(context).pop();
                }
                if (!isSameLoading) {
                  songstreamBloc.add(
                    GetSongUrlOnShuffleEvent(songData: widget.songData),
                  );
                }
              } else if (widget.tabRouteENUM == TabRouteENUM.playlist ||
                  widget.tabRouteENUM == TabRouteENUM.download) {
                if (!isSameLoading) {
                  songstreamBloc.add(
                    PlaySongFromPlaylistEvent(
                      songData: widget.songData,
                      songIndex: widget.songIndex,
                      playlistSongs: widget.playlistSongs!,
                    ),
                  );
                }
              } else {
                if (!isSameLoading) {
                  songstreamBloc.add(
                    PlayIndividualSongEvent(
                      songData: widget.songData,
                      songIndex: widget.songIndex,
                    ),
                  );
                }
              }

              if (widget.tabRouteENUM != TabRouteENUM.upNext) {
                AudioPlayerSheetController.instance.openPlayer(
                  context: context,
                  routeData: {
                    'songindex': widget.songIndex,
                    'songdata': widget.songData,
                    'route': SongMiniPlayerRoute.songRoute,
                    'isplaylist':
                        widget.tabRouteENUM == TabRouteENUM.playlist ||
                            widget.tabRouteENUM == TabRouteENUM.download,
                    'quality': quality,
                  },
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.07),
                            width: 0.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox.expand(
                            child: cacheImage(
                              imageUrl: widget.songData.thumbnail,
                              width: 54,
                              height: 54,
                              islocal: widget.songData.isLocal,
                            ),
                          ),
                        ),
                      ),
                      if (isCurrent)
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.equalizer_rounded,
                            color: Colors.white,
                            size: 23,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        animatedText(
                          text: widget.songData.songName,
                          animate: false,
                          style: TextStyle(
                            color: isCurrent
                                ? ComposerPalette.accent
                                : palette.label,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        animatedText(
                          text: widget.songData.artist.name,
                          animate: false,
                          style: TextStyle(
                            color: palette.secondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.songData.duration.isNotEmpty)
                    Text(
                      widget.songData.duration,
                      style: TextStyle(
                        color: palette.tertiary,
                        fontSize: 10,
                      ),
                    ),
                  const SizedBox(width: 4),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showOptionsMenu(context),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: InkWell(
                          key: _menuButtonKey,
                          onTap: () => _showOptionsMenu(context),
                          customBorder: const CircleBorder(),
                          child: CircleAvatar(
                            backgroundColor: accentColor.withValues(alpha: 0.1),
                            radius: 12,
                            child: Icon(
                              Icons.more_vert,
                              color: accentColor,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 88, right: 20),
          child: Divider(
            height: 1,
            thickness: 0.7,
            color: palette.separator,
          ),
        ),
      ],
    );
  }
}
