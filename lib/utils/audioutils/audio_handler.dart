import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:nex_music/bloc/favorites_bloc/bloc/favorites_bloc.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/repository/db_repository/db_repository.dart';

class AudioPlayerHandler extends BaseAudioHandler {
  static const String customActionToggleFavorite = 'toggle_favorite';
  static const String customActionToggleLoop = 'toggle_loop';

  final AudioPlayer _player;
  SongstreamBloc? songstreamBloc;
  FavoritesBloc? _favoritesBloc;
  DbRepository? _dbRepository;

  bool _isFavorite = false;
  int _favoriteCheckToken = 0;
  PlaybackEvent? _lastPlaybackEvent;
  StreamSubscription<PlaybackEvent>? _playbackEventSub;
  StreamSubscription<LoopMode>? _loopModeSub;
  StreamSubscription<FavoritesState>? _favoritesSub;

  AudioPlayerHandler(this._player) {
    _playbackEventSub = _player.playbackEventStream.listen((event) {
      _lastPlaybackEvent = event;
      playbackState.add(_transformEvent(event));
    });
    _loopModeSub = _player.loopModeStream.listen((_) {
      _refreshPlaybackState();
    });
  }

  void setSongstreamBloc(SongstreamBloc bloc) {
    songstreamBloc = bloc;
  }

  void setDbRepository(DbRepository repo) {
    _dbRepository = repo;
    final currentId =
        mediaItem.value?.id ?? songstreamBloc?.getCurrentSongData?.vId;
    if (currentId != null && currentId.isNotEmpty) {
      _syncFavoriteStatus(currentId);
    }
  }

  void setFavoritesBloc(FavoritesBloc bloc) {
    _favoritesBloc = bloc;
    _favoritesSub?.cancel();
    _favoritesSub = bloc.stream.listen((state) {
      final currentId =
          mediaItem.value?.id ?? songstreamBloc?.getCurrentSongData?.vId;
      if (currentId == null || currentId.isEmpty) return;

      if (state is IsFavoritesState && state.vId == currentId) {
        if (_isFavorite != state.isFavorites) {
          _isFavorite = state.isFavorites;
          _refreshPlaybackState();
        }
      } else if (state is ErrorStateFavorites) {
        _syncFavoriteStatusFromDb(currentId);
      }
    });

    final currentId =
        mediaItem.value?.id ?? songstreamBloc?.getCurrentSongData?.vId;
    if (currentId != null && currentId.isNotEmpty) {
      _syncFavoriteStatus(currentId);
    }
  }

  void _refreshPlaybackState() {
    playbackState.add(_transformEvent(_lastPlaybackEvent ?? PlaybackEvent()));
  }

  Future<void> _syncFavoriteStatus(String vId) async {
    if (vId.isEmpty) {
      if (_isFavorite) {
        _isFavorite = false;
        _refreshPlaybackState();
      }
      return;
    }

    final favBloc = _favoritesBloc;
    if (favBloc != null) {
      final state = favBloc.state;
      if (state is IsFavoritesState && state.vId == vId) {
        if (_isFavorite != state.isFavorites) {
          _isFavorite = state.isFavorites;
          _refreshPlaybackState();
        }
      }
      favBloc.add(IsFavoritesEvent(vId: vId));
      return;
    }

    await _syncFavoriteStatusFromDb(vId);
  }

  Future<void> _syncFavoriteStatusFromDb(String vId) async {
    final repo = _dbRepository;
    if (repo == null || vId.isEmpty) return;
    final token = ++_favoriteCheckToken;
    try {
      final isFav = await repo.getIsFavorites(vId);
      if (token != _favoriteCheckToken) return;
      final currentId =
          mediaItem.value?.id ?? songstreamBloc?.getCurrentSongData?.vId;
      if (currentId != vId) return;
      if (_isFavorite != isFav) {
        _isFavorite = isFav;
        _refreshPlaybackState();
      }
    } catch (e) {
      debugPrint('Error checking favorite status for notification: $e');
    }
  }

  Future<void> _toggleFavorite() async {
    final song = songstreamBloc?.getCurrentSongData;
    if (song == null) return;

    final wasFav = _isFavorite;
    _isFavorite = !wasFav;
    _refreshPlaybackState();

    final favBloc = _favoritesBloc;
    if (favBloc != null) {
      if (wasFav) {
        favBloc.add(RemoveFromFavoritesEvent(vId: song.vId));
      } else {
        favBloc.add(AddToFavoritesEvent(song: song));
      }
      return;
    }

    final repo = _dbRepository;
    if (repo != null) {
      try {
        if (wasFav) {
          await repo.removeFromFavorites(song.vId);
        } else {
          await repo.addToFavorites(song);
        }
      } catch (e) {
        debugPrint('Error toggling favorite from notification: $e');
        _isFavorite = wasFav;
        _refreshPlaybackState();
      }
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final targetMode = (repeatMode == AudioServiceRepeatMode.one ||
            repeatMode == AudioServiceRepeatMode.all)
        ? LoopMode.one
        : LoopMode.off;
    if (_player.loopMode != targetMode) {
      if (songstreamBloc != null) {
        songstreamBloc!.add(LoopEvent());
      } else {
        await _player.setLoopMode(targetMode);
      }
    }
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final wantLoop = shuffleMode == AudioServiceShuffleMode.none;
    final targetMode = wantLoop ? LoopMode.one : LoopMode.off;
    if (_player.loopMode != targetMode) {
      if (songstreamBloc != null) {
        songstreamBloc!.add(LoopEvent());
      } else {
        await _player.setLoopMode(targetMode);
      }
    }
  }

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? extras]) async {
    switch (name) {
      case customActionToggleFavorite:
        await _toggleFavorite();
        break;
      case customActionToggleLoop:
        if (songstreamBloc != null) {
          songstreamBloc!.add(LoopEvent());
        } else {
          await _player.setLoopMode(
            _player.loopMode == LoopMode.one ? LoopMode.off : LoopMode.one,
          );
        }
        break;
    }
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  void setMediaItem(MediaItem mediaItem) {
    final previousId = this.mediaItem.value?.id;
    if (previousId != mediaItem.id) {
      final favState = _favoritesBloc?.state;
      if (favState is IsFavoritesState && favState.vId == mediaItem.id) {
        _isFavorite = favState.isFavorites;
      } else {
        _isFavorite = false;
      }
    }
    this.mediaItem.add(mediaItem);
    _refreshPlaybackState();
    if (mediaItem.id.isNotEmpty) {
      _syncFavoriteStatus(mediaItem.id);
    }
  }

  // Update the duration of the current song in control center
  void updateMediaItemDuration(Duration duration) {
    final currentMediaItem = mediaItem.value;
    if (currentMediaItem != null) {
      mediaItem.add(currentMediaItem.copyWith(duration: duration));
    }
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop(); // clears the notification
    _isFavorite = false;
    mediaItem.add(null); // clear media item
  }

  Future<void> dispose() async {
    await _playbackEventSub?.cancel();
    await _loopModeSub?.cancel();
    await _favoritesSub?.cancel();
  }

  PlaybackState _transformEvent(PlaybackEvent event) {
    final isLoop = _player.loopMode == LoopMode.one;
    return PlaybackState(
      controls: [
        MediaControl.custom(
          androidIcon: _isFavorite
              ? 'drawable/ic_media_fav_filled'
              : 'drawable/ic_media_fav_outline',
          label: _isFavorite ? 'Unlike' : 'Like',
          name: customActionToggleFavorite,
        ),
        MediaControl.skipToPrevious,
        _player.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.custom(
          androidIcon:
              isLoop ? 'drawable/ic_media_loop' : 'drawable/ic_media_shuffle',
          label: isLoop ? 'Loop' : 'Shuffle',
          name: customActionToggleLoop,
        ),
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.skipToPrevious,
        MediaAction.skipToNext,
        MediaAction.setRepeatMode,
        MediaAction.setShuffleMode,
      },
      // On Android < 13, compact view indices reference native notification
      // actions (skipToPrevious=0, play/pause=1, skipToNext=2).
      androidCompactActionIndices: const [0, 1, 2],
      repeatMode:
          isLoop ? AudioServiceRepeatMode.one : AudioServiceRepeatMode.none,
      shuffleMode:
          isLoop ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all,
      processingState: _player.processingState.toAudioServiceState(),
      playing: _player.playing,
      updatePosition: _player.position,
      bufferedPosition: _player.bufferedPosition,
      speed: _player.speed,
      queueIndex: 0,
    );
  }

  @override
  Future<void> skipToNext() async {
    songstreamBloc?.add(PlayNextSongEvent());
    debugPrint("SKIP TO NEXT CLICKED");
  }

  @override
  Future<void> skipToPrevious() async {
    songstreamBloc?.add(PlayPreviousSongEvent());
    debugPrint("SKIP TO PREVIOUS CLICKED");
  }
}

extension on ProcessingState {
  AudioProcessingState toAudioServiceState() {
    switch (this) {
      case ProcessingState.idle:
        return AudioProcessingState.idle;
      case ProcessingState.loading:
        return AudioProcessingState.loading;
      case ProcessingState.buffering:
        return AudioProcessingState.buffering;
      case ProcessingState.ready:
        return AudioProcessingState.ready;
      case ProcessingState.completed:
        return AudioProcessingState.completed;
      // ignore: unreachable_switch_default
      default:
        return AudioProcessingState.idle;
    }
  }
}
