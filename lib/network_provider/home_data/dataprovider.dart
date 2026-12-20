import 'dart:convert';
import 'dart:io';

import 'package:dart_ytmusic_api/types.dart' as yt;
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/yt_music.dart';
import 'package:flutter/foundation.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/enum/quality.dart';
import 'package:nex_music/model/lyric_model.dart';
import 'package:nex_music/model/song_raw_data.dart';
import 'package:nex_music/network_provider/home_data/lyrics_network_provider.dart';
import 'package:nex_music/secrets/gcp_key.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class DataProvider {
  final YTMusic _ytMusic;
  final YoutubeExplode _youtubeExplode;
  final LyricsNetworkProvider _lyricsNetworkProvider;

  DataProvider({
    required YTMusic ytMusic,
    required YoutubeExplode youtubeExplode,
  })  : _ytMusic = ytMusic,
        _youtubeExplode = youtubeExplode,
        _lyricsNetworkProvider = LyricsNetworkProvider(ytMusic: ytMusic);

  Future<LyricModel?> getLyrics({
    required String title,
    required String artist,
    required String videoId,
    int? durationSeconds,
  }) {
    return _lyricsNetworkProvider.fetchLyrics(
      title: title,
      artist: artist,
      videoId: videoId,
      durationSeconds: durationSeconds,
    );
  }

  Future<LyricModel?> getLyricsYtOnly({
    required String title,
    required String artist,
    required String videoId,
    int? durationSeconds,
  }) {
    return _lyricsNetworkProvider.fetchYtMusicOnly(
      title: title,
      artist: artist,
      videoId: videoId,
      durationSeconds: durationSeconds,
    );
  }

  Future<LyricModel?> getLyricsLrclibOnly({
    required String title,
    required String artist,
    int? durationSeconds,
  }) {
    return _lyricsNetworkProvider.fetchLrclibOnly(
      title: title,
      artist: artist,
      durationSeconds: durationSeconds,
    );
  }

//cancel all ongoing request
  void cancelRequest() {
    // _ytMusic.dio.close();//remove in new version 1.3.6
    _youtubeExplode.close();
  }

  Future<void> _ensureInitialized() async {
    if (!_ytMusic.hasInitialized) {
      final savedCookies = HiveDataBaseSingleton.instance.ytMusicCookie;
      await _ytMusic.initialize(
        cookies: savedCookies,
        dataApiKey: ytApIKey,
      );
    }
    final savedCookies = HiveDataBaseSingleton.instance.ytMusicCookie;
    if (savedCookies != null && savedCookies.isNotEmpty) {
      if (!_ytMusic.isAuthenticated) {
        _ytMusic.setCookies(savedCookies);
      }
    }
  }

  Future<void> updateYtMusicCookies(String? cookies) async {
    if (cookies != null && cookies.isNotEmpty) {
      _ytMusic.setCookies(cookies);
    } else {
      _ytMusic.clearCookies();
    }
  }

  Future<void> reportPlayback({
    required String videoId,
    required int songDuration,
    int? listenedSeconds,
  }) async {
    await _ensureInitialized();
    await _ytMusic.reportPlayback(
      videoId: videoId,
      songDuration: songDuration,
      listenedSeconds: listenedSeconds,
    );
  }

  //get home section data
  Future<
      ({
        List<yt.HomeSection> homeSectionData,
        List<yt.SongDetailed> quickPicks
      })> homeScreenSongs(
    String inputPrompt, {
    Future<String> Function()? inputPromptLoader,
  }) async {
    await _ensureInitialized();
    final isRecommendationOn =
        HiveDataBaseSingleton.instance.recommendationStatus;
    final savedCookies = HiveDataBaseSingleton.instance.ytMusicCookie;
    if (isRecommendationOn && savedCookies != null && savedCookies.isNotEmpty) {
      _ytMusic.setCookies(savedCookies);
    } else {
      _ytMusic.clearCookies();
    }

    debugPrint(
        '[YTRecommendations] Fetching home feed. RecommendationsOn=$isRecommendationOn, HasCookies=${savedCookies != null && savedCookies.isNotEmpty}, Authenticated=${_ytMusic.isAuthenticated}, SapisidLoaded=${_ytMusic.sapisid != null}');

    final homeSectionData =
        await _ytMusic.getHome(country: isRecommendationOn ? null : 'IN');

    // Only run the search-based quick picks fallback if home shelves returned no songs.
    final hasSongsInHome = homeSectionData.any(
      (s) => s.contents.whereType<yt.SongDetailed>().isNotEmpty,
    );
    final quickPicks = hasSongsInHome
        ? const <yt.SongDetailed>[]
        : await _ytMusic.searchSongs(
            inputPromptLoader != null ? await inputPromptLoader() : inputPrompt,
            minResults: 20,
          );

    debugPrint(
        '[YTRecommendations] Loaded ${homeSectionData.length} home shelves from YouTube Music:');
    for (final s in homeSectionData) {
      final songCount = s.contents.whereType<yt.SongDetailed>().length;
      debugPrint(
          '   • "${s.title}" [stableTitle: ${s.stableTitle}, songs: $songCount, totalItems: ${s.contents.length}]');
    }

    return (homeSectionData: homeSectionData, quickPicks: quickPicks);
  }

  // Get playlist videos via YTMusic
  Future<List<yt.VideoDetailed>> getPlaylistVideos(String playlistId) async {
    await _ensureInitialized();
    return await _ytMusic.getPlaylistVideos(playlistId);
  }

  // Get full album via YTMusic
  Future<yt.AlbumFull> getAlbum(String albumId) async {
    await _ensureInitialized();
    return await _ytMusic.getAlbum(albumId);
  }

  // Get full playlist details via YTMusic
  Future<yt.PlaylistFull> getPlaylist(String playlistId) async {
    await _ensureInitialized();
    return await _ytMusic.getPlaylist(playlistId);
  }

  Future<StreamManifest> songStreamUrl(String songId) {
    return _youtubeExplode.videos.streamsClient.getManifest(
      songId,
      requireWatchPage: false,
      validateStreams: false,
    );
  }

  final HttpClient _streamHttpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  String? _cachedVisitorData;
  int _cachedVisitorDataExpiryMs = 0;

  // Removes the cached visitorData files
  Future<void> clearVisitorDataCache() async {
    _cachedVisitorData = null;
    _cachedVisitorDataExpiryMs = 0;
    try {
      final tempDir =
          Directory('${(await getTemporaryDirectory()).path}/streamTemp');
      for (final name in const [
        'visitordata.json',
        'verified_visitordata.json'
      ]) {
        final file = File('${tempDir.path}/$name');
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (_) {}
  }

  Future<String?> _loadVerifiedVisitorData() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_cachedVisitorData != null && now < _cachedVisitorDataExpiryMs) {
      return _cachedVisitorData;
    }
    try {
      final tempDir =
          Directory('${(await getTemporaryDirectory()).path}/streamTemp');
      final file = File('${tempDir.path}/verified_visitordata.json');
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is List && decoded.length == 2) {
          final token = decoded[0] as String?;
          final savedAt = decoded[1] as int?;
          if (token != null &&
              token.isNotEmpty &&
              savedAt != null &&
              now < savedAt + 6 * 3600000) {
            _cachedVisitorData = token;
            _cachedVisitorDataExpiryMs = savedAt + 6 * 3600000;
            return token;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveVerifiedVisitorData(String token) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _cachedVisitorData = token;
    _cachedVisitorDataExpiryMs = now + 6 * 3600000;
    try {
      final tempDir =
          Directory('${(await getTemporaryDirectory()).path}/streamTemp');
      if (!tempDir.existsSync()) {
        tempDir.createSync(recursive: true);
      }
      final file = File('${tempDir.path}/verified_visitordata.json');
      await file.writeAsString(jsonEncode([token, now]), flush: true);
    } catch (_) {}
  }

  Future<String?> _fetchFreshVisitorData() async {
    try {
      final vdReq = await _streamHttpClient
          .getUrl(Uri.parse('https://www.youtube.com/sw.js_data'));
      vdReq.headers.set(
        'User-Agent',
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36',
      );
      final vdRes = await vdReq.close();
      final vdBody = await vdRes.transform(utf8.decoder).join();
      if (vdRes.statusCode == 200 && vdBody.contains(")]}'")) {
        final cleaned = vdBody.replaceFirst(")]}'", '');
        return jsonDecode(cleaned)[0][2][0][0][13] as String?;
      }
    } catch (e) {
      debugPrint('[DataProvider] Fresh visitorData fetch failed: $e');
    }
    return null;
  }

  // Fast VISIONOS audio stream resolver using a cached, CDN-verified visitorData.

  // Fast path: single keep-alive POST to `/youtubei/v1/player` (~150-250ms).
  //  Recovery path: if YouTube assigns a poisoned A/B visitorData bucket (which
  //   returns HTTP 403 on `googlevideo.com` even when playabilityStatus is OK),
  //   rotates up to 4 fresh visitorData tokens until one passes a `Range: bytes=0-0`
  //   probe, then persists that known-good token for 6 hours.
  Future<SongRawData> fetchFreshVisionOsStream(
    String songId,
    AudioQuality quality, {
    bool forceRefresh = false,
  }) async {
    const visionOsUa =
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15';

    // Try cached verified visitorData first unless caller forced a refresh.
    String? cachedVd;
    if (!forceRefresh) {
      cachedVd = await _loadVerifiedVisitorData();
    } else {
      await clearVisitorDataCache();
    }

    final int maxAttempts = cachedVd != null ? 5 : 4;
    Object? lastError;

    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      final bool usingCached = attempt == 0 && cachedVd != null;
      final String? visitorData =
          usingCached ? cachedVd : await _fetchFreshVisitorData();

      try {
        final req = await _streamHttpClient.postUrl(
          Uri.parse(
              'https://www.youtube.com/youtubei/v1/player?prettyPrint=false'),
        );
        req.headers.set('User-Agent', visionOsUa);
        req.headers.set('X-Youtube-Client-Name', 'VISIONOS');
        req.headers.set('X-Youtube-Client-Version', '1.02');
        if (visitorData != null) {
          req.headers.set('X-Goog-Visitor-Id', visitorData);
        }
        req.headers.set(
          'X-Goog-FieldMask',
          'playabilityStatus.status,playabilityStatus.reason,streamingData.adaptiveFormats',
        );
        req.headers.set('Origin', 'https://www.youtube.com');
        req.headers.set('Sec-Fetch-Mode', 'navigate');
        req.headers.set('Content-Type', 'application/json');
        req.write(jsonEncode({
          'context': {
            'client': {
              'clientName': 'VISIONOS',
              'clientVersion': '1.02',
              'deviceMake': 'Apple',
              'deviceModel': 'RealityDevice17,1',
              'userAgent': visionOsUa,
              'osName': 'visionOS',
              'osVersion': '26.5.23O471',
              'hl': 'en',
              'timeZone': 'UTC',
              'utcOffsetMinutes': 0,
              if (visitorData != null) 'visitorData': visitorData,
            },
          },
          'videoId': songId,
        }));

        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        final json = jsonDecode(body) as Map<String, dynamic>;
        final status = json['playabilityStatus']?['status'];
        final adaptive =
            (json['streamingData']?['adaptiveFormats'] as List?) ?? const [];
        final audioFormats = adaptive
            .whereType<Map<String, dynamic>>()
            .where((f) =>
                (f['mimeType'] as String? ?? '').startsWith('audio/') &&
                f['url'] != null)
            .toList();

        if (audioFormats.isEmpty) {
          final reason = json['playabilityStatus']?['reason'] ?? status;
          lastError = Exception('No playable VISIONOS audio streams ($reason)');
          // Rotate visitorData on bot-check/LOGIN_REQUIRED.
          if (status == 'LOGIN_REQUIRED' && attempt + 1 < maxAttempts) {
            await clearVisitorDataCache();
            continue;
          }
          throw lastError;
        }

        // Pick preferred format matching AudioQuality.
        List<int> preferredTags;
        switch (quality) {
          case AudioQuality.high:
            preferredTags = const [141, 251, 140];
          case AudioQuality.medium:
            preferredTags = const [250, 139, 140];
          case AudioQuality.low:
            preferredTags = const [249, 139];
        }
        final orderedCandidates = <Map<String, dynamic>>[
          for (final tag in preferredTags)
            ...audioFormats.where((f) => f['itag'] == tag),
          ...audioFormats.where((f) => !preferredTags.contains(f['itag'])),
        ];

        Map<String, dynamic> selectedFormat = orderedCandidates.first;

        // Only probe with Range: bytes=0-0 when establishing/rotating visitorData.
        // Once verified, subsequent songs skip the probe for instant startup.
        if (!usingCached) {
          Map<String, dynamic>? workingFormat;
          int? lastProbeStatus;
          for (final candidate in orderedCandidates) {
            final probeUri = Uri.parse(candidate['url'] as String);
            try {
              final probeReq = await _streamHttpClient.getUrl(probeUri);
              probeReq.headers.set('Range', 'bytes=0-0');
              final probeRes = await probeReq.close();
              lastProbeStatus = probeRes.statusCode;
              await probeRes.listen((_) {}).cancel();
              if (probeRes.statusCode == 200 || probeRes.statusCode == 206) {
                workingFormat = candidate;
                break;
              }
            } catch (_) {}
          }
          if (workingFormat == null) {
            lastError = Exception(
              'All VISIONOS audio streams rejected (last HTTP $lastProbeStatus)',
            );
            // Poisoned A/B visitorData bucket rotate and try again.
            if (attempt + 1 < maxAttempts) {
              continue;
            }
            throw lastError;
          }
          selectedFormat = workingFormat;
          if (visitorData != null) {
            await _saveVerifiedVisitorData(visitorData);
          }
        }

        final codecs = <String>[];
        int totalBytes = 0;
        for (final f in audioFormats) {
          final mime = f['mimeType'] as String? ?? '';
          final match = RegExp(r'codecs="([^"]+)"').firstMatch(mime);
          if (match != null) codecs.add(match.group(1)!);
          final cl = int.tryParse(f['contentLength']?.toString() ?? '') ?? 0;
          if (cl > totalBytes) totalBytes = cl;
        }

        return SongRawData(
          url: Uri.parse(selectedFormat['url'] as String),
          codecs: codecs,
          totalBytes: totalBytes,
        );
      } catch (e) {
        lastError = e;
        if (usingCached) {
          await clearVisitorDataCache();
        }
        if (attempt + 1 >= maxAttempts) {
          rethrow;
        }
      }
    }

    throw lastError ?? Exception('Failed to resolve VISIONOS audio stream');
  }

  Future<yt.SongFull> getSongForDeeplinkSearchSong(String songId) async {
    return await _ytMusic.getSong(songId);
  }

  Future<yt.VideoFull> getSongForDeeplinkSearchVideo(String songId) async {
    return await _ytMusic.getVideo(songId);
  }

  //search suggestion
  Future<List<String>> searchSuggestion(String query) async {
    return await _ytMusic.getSearchSuggestions(query);
  }

  //search in songs
  Future<List<yt.SongDetailed>> searchSong(String inputText) async {
    await _ensureInitialized();
    return await _ytMusic.searchSongs(inputText);
  }

  Future<yt.SearchPage<yt.SongDetailed>> searchSongPage(
    String inputText, {
    String? continuationToken,
    int minResults = 50,
  }) async {
    await _ensureInitialized();
    return await _ytMusic.searchSongsPaginated(
      inputText,
      continuationToken: continuationToken,
      minResults: minResults,
    );
  }

  //search in videos
  Future<List<yt.VideoDetailed>> searchVideo(String inputText) async {
    await _ensureInitialized();
    return await _ytMusic.searchVideos(inputText);
  }

  Future<yt.SearchPage<yt.VideoDetailed>> searchVideoPage(
    String inputText, {
    String? continuationToken,
    int minResults = 50,
  }) async {
    await _ensureInitialized();
    return await _ytMusic.searchVideosPaginated(
      inputText,
      continuationToken: continuationToken,
      minResults: minResults,
    );
  }

  //search In playlist
  Future<List<yt.PlaylistDetailed>> searchPlaylist(String inputText) async {
    await _ensureInitialized();
    return await _ytMusic.searchPlaylists(inputText);
  }

  //search artist
  Future<List<yt.ArtistDetailed>> searchArtist(String inputText) async {
    await _ensureInitialized();
    return await _ytMusic.searchArtists(inputText);
  }

  //search Albums
  Future<List<AlbumDetailed>> searchAlbums(String inputText) async {
    await _ensureInitialized();
    return await _ytMusic.searchAlbums(inputText);
  }

  //get Artist songs
  Future<List<yt.SongDetailed>> getArtistSongs(String artistId) async {
    await _ensureInitialized();
    return await _ytMusic.getArtistSongs(artistId);
  }

  //get artist album
  Future<List<AlbumDetailed>> getArtistAlbums(String artistId) async {
    await _ensureInitialized();
    return await _ytMusic.getArtistAlbums(artistId);
  }

  //get artist full details
  Future<yt.ArtistFull> getArtist(String artistId) async {
    await _ensureInitialized();
    return await _ytMusic.getArtist(artistId);
  }

  //get artist singles
  Future<List<AlbumDetailed>> getArtistSingles(String artistId) async {
    return await _ytMusic.getArtistSingles(artistId);
  }

  //get up next songs for radio feature
  Future<List<UpNextsDetails>> getUpNexts(String videoId) async {
    return await _ytMusic.getUpNexts(videoId);
  }
}
