import 'package:flutter/foundation.dart';
import 'package:nex_music/bloc/songstream_bloc/bloc/songstream_bloc.dart';
import 'package:nex_music/model/songmodel.dart';

String? songIdOf(SongstreamState state) {
  if (state is LoadingState) return state.songData.vId;
  if (state is PlayingState) return state.songData.vId;
  if (state is PausedState) return state.songData.vId;
  return null;
}

// Returns true only when the song changes, not when play/pause toggles.
bool songChanged(SongstreamState previous, SongstreamState current) {
  final currentId = songIdOf(current);
  return currentId != null && currentId != songIdOf(previous);
}

Songmodel songFrom(SongstreamState state, Songmodel fallback) {
  if (state is LoadingState) return state.songData;
  if (state is PlayingState) return state.songData;
  if (state is PausedState) return state.songData;
  return fallback;
}

String compactCount(int count) {
  String format(double value, String suffix) {
    final text = value.toStringAsFixed(1);
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}$suffix';
  }

  if (count >= 1000000000) return format(count / 1000000000, 'B');
  if (count >= 1000000) return format(count / 1000000, 'M');
  if (count >= 1000) return format(count / 1000, 'K');
  return count.toString();
}

// Returns a formatted view count, or null when the song has no view count.
String? viewCountLabel(Songmodel song) {
  final views = song.views;
  debugPrint(
    '[ViewCount] vId=${song.vId} views=$views isLocal=${song.isLocal}',
  );
  if (song.isLocal || views == null || views <= 0) return null;
  return '${compactCount(views)} views';
}
