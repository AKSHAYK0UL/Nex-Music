import 'dart:collection';

import 'package:dart_ytmusic_api/types.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/helper_function/general/thumbnail.dart';
import 'package:nex_music/helper_function/general/timeformate.dart';
import 'package:nex_music/model/artistmodel.dart';
import 'package:nex_music/model/playlistmodel.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class RepositoryHelperFunction {
  // Get QuickPicks
  static Future<List<Songmodel>> getQuickPicks(
      List<SongDetailed> quickPicks, ThumbnailQuality quality) async {
    List<Songmodel> songsList = [];
    for (var i = 0; i < quickPicks.length; i++) {
      final quickPicksDataObj = quickPicks[i];
      songsList.add(
        Songmodel(
          vId: quickPicksDataObj.videoId,
          songName: quickPicksDataObj.name,
          artist: quickPicksDataObj.artist,
          thumbnail: getThumbnail(quickPicksDataObj.thumbnails, quality),
          duration: timeFormate(quickPicksDataObj.duration ?? 0),
          date: quickPicksDataObj.date,
          views: quickPicksDataObj.views,
        ),
      );
    }
    return songsList;
  }

  //Get PlayList
  static List<PlayListmodel> getPlaylists(List<HomeSection> homeSection) {
    List<PlayListmodel> playlists = [];

    for (int i = 0; i < homeSection.length; i++) {
      HomeSection section = homeSection[i];
      final titleLower = section.title.toLowerCase();
      if (titleLower.contains("album") || titleLower.contains("release")) {
        continue;
      }

      if (section.contents.isNotEmpty) {
        for (int j = 0; j < section.contents.length; j++) {
          var content = section.contents[j];
          if (content is PlaylistDetailed &&
              !content.playlistId.startsWith("MPREb_") &&
              !content.playlistId.startsWith("OLAK")) {
            playlists.add(
              PlayListmodel(
                playListId: content.playlistId,
                playlistName: content.name,
                artistBasic: content.artist,
                thumbnail: getThumbnail(content.thumbnails),
              ),
            );
          }
        }
      }
    }
    return playlists;
  }

  //Get Albums
  static List<PlayListmodel> getAlbums(List<HomeSection> homeSection) {
    List<PlayListmodel> albums = [];

    for (int i = 0; i < homeSection.length; i++) {
      HomeSection section = homeSection[i];
      final titleLower = section.title.toLowerCase();
      final isAlbumSection =
          titleLower.contains("album") || titleLower.contains("release");

      if (section.contents.isNotEmpty) {
        for (int j = 0; j < section.contents.length; j++) {
          var content = section.contents[j];
          if (content is AlbumDetailed) {
            albums.add(
              PlayListmodel(
                playListId: content.albumId.isNotEmpty
                    ? content.albumId
                    : content.playlistId,
                playlistName: content.name,
                artistBasic: content.artist,
                thumbnail: getThumbnail(content.thumbnails),
              ),
            );
          } else if (content is PlaylistDetailed &&
              (isAlbumSection ||
                  content.playlistId.startsWith("MPREb_") ||
                  content.playlistId.startsWith("OLAK"))) {
            albums.add(
              PlayListmodel(
                playListId: content.playlistId,
                playlistName: content.name,
                artistBasic: content.artist,
                thumbnail: getThumbnail(content.thumbnails),
              ),
            );
          }
        }
      }
    }
    return albums;
  }

//get songs
  static List<Songmodel> getSongsList(
      List<SongFull> songList, List<int> songsDuration) {
    List<Songmodel> loadedSongsList = [];

    for (int i = 0; i < songList.length; i++) {
      final playlistSongsData = songList[i];

      loadedSongsList.add(
        Songmodel(
          vId: playlistSongsData.videoId,
          songName: playlistSongsData.name,
          artist: playlistSongsData.artist,
          thumbnail: getThumbnail(playlistSongsData.thumbnails),
          duration: songsDuration[i] == 0 ? "" : timeFormate(songsDuration[i]),
        ),
      );
    }

    return loadedSongsList;
  }

  //PlaylistDetailed to PlayListModel
  static List<PlayListmodel> getPlaylistDetailedToPlayListModel(
      List<PlaylistDetailed> detailedPlaylist) {
    List<PlayListmodel> playlists = [];

    for (int i = 0; i < detailedPlaylist.length; i++) {
      final playlist = detailedPlaylist[i];

      playlists.add(
        PlayListmodel(
          playListId: playlist.playlistId,
          playlistName: playlist.name,
          artistBasic: playlist.artist,
          thumbnail: getThumbnail(playlist.thumbnails),
          date: playlist.date,
          views: playlist.views,
        ),
      );
    }

    return playlists;
  }

  //artist
  static List<ArtistModel> getArtist(List<ArtistDetailed> artist) {
    final artists = artist
        .map(
          (art) => ArtistModel(
            artist: ArtistBasic(name: art.name, artistId: art.artistId),
            thumbnail: getThumbnail(art.thumbnails),
          ),
        )
        .toList();
    return artists;
  }

  //album to playlist
  static List<PlayListmodel> albumsToPlaylist(List<AlbumDetailed> album) {
    List<PlayListmodel> playlist = [];
    for (int i = 0; i < album.length; i++) {
      final data = album[i];
      playlist.add(
        PlayListmodel(
          playListId: data.albumId.isNotEmpty ? data.albumId : data.playlistId,
          playlistName: data.name,
          artistBasic: data.artist,
          thumbnail: getThumbnail(data.thumbnails),
          date: data.date ?? data.year?.toString(),
          views: data.views,
        ),
      );
    }
    return playlist;
  }

  // VideoDetailed to SongModel
  static Songmodel convertVideoDetailedToSongModel(
    VideoDetailed video, {
    ThumbnailQuality quality = ThumbnailQuality.medium,
  }) {
    return Songmodel(
      vId: video.videoId,
      songName: video.name,
      artist: video.artist,
      thumbnail: getThumbnail(video.thumbnails, quality),
      duration: timeFormate(video.duration ?? 0),
      date: video.date,
      views: video.views,
    );
  }

  // List of VideoDetailed to list of Songmodel
  static List<Songmodel> convertVideoDetailedListToSongModelList(
    List<VideoDetailed> videos, {
    ThumbnailQuality quality = ThumbnailQuality.medium,
  }) {
    return videos
        .map((v) => convertVideoDetailedToSongModel(v, quality: quality))
        .toList();
  }

  // SongDetailed to SongModel
  static Songmodel convertSongDetailedToSongModel(
    SongDetailed song, {
    ThumbnailQuality quality = ThumbnailQuality.medium,
  }) {
    return Songmodel(
      vId: song.videoId,
      songName: song.name,
      artist: song.artist,
      thumbnail: getThumbnail(song.thumbnails, quality),
      duration: timeFormate(song.duration ?? 0),
      date: song.date,
      views: song.views,
    );
  }

  // List of SongDetailed to list of Songmodel
  static List<Songmodel> convertSongDetailedListToSongModelList(
    List<SongDetailed> songs, {
    ThumbnailQuality quality = ThumbnailQuality.medium,
  }) {
    return songs
        .map((s) => convertSongDetailedToSongModel(s, quality: quality))
        .toList();
  }

  //SongFull to SongModel
  static Songmodel convertSongFullToSongModel(SongFull songfull) {
    return Songmodel(
        vId: songfull.videoId,
        songName: songfull.name,
        artist: songfull.artist,
        thumbnail: getThumbnail(songfull.thumbnails),
        duration: songfull.duration == 0 ? "" : timeFormate(songfull.duration));
  }

  //VideoFull to SongModel
  static Songmodel convertVideoFullToSongModel(VideoFull videofull) {
    return Songmodel(
        vId: videofull.videoId,
        songName: videofull.name,
        artist: videofull.artist,
        thumbnail: getThumbnail(videofull.thumbnails),
        duration:
            videofull.duration == 0 ? "" : timeFormate(videofull.duration));
  }

  //UpNextsDetails to SongModel
  static Songmodel convertUpNextsDetailsToSongModel(
      UpNextsDetails upNextsDetails) {
    return Songmodel(
        vId: upNextsDetails.videoId,
        songName: upNextsDetails.title,
        artist: upNextsDetails.artists,
        thumbnail: getThumbnail(upNextsDetails.thumbnails),
        duration: upNextsDetails.duration == 0
            ? ""
            : timeFormate(upNextsDetails.duration));
  }

  // Convert list of UpNextsDetails to list of Songmodel
  static List<Songmodel> convertUpNextsDetailsListToSongModelList(
      List<UpNextsDetails> upNextsList) {
    return upNextsList
        .map((upNext) => convertUpNextsDetailsToSongModel(upNext))
        .toList();
  }

//list of audio codecs
  static List<String> audioCodecsFormate(
      UnmodifiableListView<AudioOnlyStreamInfo> audioStreams) {
    List<String> audioCodecs = [];
    for (var stream in audioStreams) {
      audioCodecs.add(stream.audioCodec);
    }
    return audioCodecs;
  }

  static AudioOnlyStreamInfo selectStream(
      List<AudioOnlyStreamInfo> streams, AudioQuality quality) {
    switch (quality) {
      case AudioQuality.high:
        // Prefer itag 141, 251 or 140 for high quality.
        return streams.lastWhere(
          (stream) =>
              stream.tag == 141 || stream.tag == 251 || stream.tag == 140,
          orElse: () => streams.first,
        );
      case AudioQuality.medium:
        // Choose itag 250 or 139 for medium quality.
        return streams.lastWhere(
          (stream) => stream.tag == 250 || stream.tag == 139,
          orElse: () => streams.first,
        );
      case AudioQuality.low:
        // Select itag 249 for low quality.
        return streams.lastWhere(
          (stream) => stream.tag == 249,
          orElse: () => streams.first,
        );
    }
  }
}
