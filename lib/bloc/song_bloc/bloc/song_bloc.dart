import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/repository/home_repo/repository.dart';

part 'song_event.dart';
part 'song_state.dart';

class SongBloc extends Bloc<SongEvent, SongState> {
  final Repository _repository;
  SongBloc(this._repository) : super(SongInitial()) {
    on<SeachInSongEvent>(_searchInSong);
    on<LoadMoreSongsEvent>(_loadMoreSongs);
  }
  //search In song
  Future<void> _searchInSong(
      SeachInSongEvent event, Emitter<SongState> emit) async {
    emit(LoadingState(query: event.inputText));
    try {
      final page = await _repository.searchSongPage(event.inputText);
      emit(SongsResultState(
        query: event.inputText,
        searchedSongs: page.items,
        continuationToken: page.continuationToken,
      ));
    } catch (e) {
      emit(ErrorState(errorMessage: e.toString()));
    }
  }

  Future<void> _loadMoreSongs(
      LoadMoreSongsEvent event, Emitter<SongState> emit) async {
    final current = state;
    if (current is! SongsResultState ||
        current.isLoadingMore ||
        current.continuationToken == null ||
        current.continuationToken!.isEmpty) {
      return;
    }

    emit(SongsResultState(
      query: current.query,
      searchedSongs: current.searchedSongs,
      continuationToken: current.continuationToken,
      isLoadingMore: true,
    ));

    try {
      final page = await _repository.searchSongPage(
        current.query,
        continuationToken: current.continuationToken,
        minResults: 20,
      );
      final seenIds = current.searchedSongs.map((s) => s.vId).toSet();
      final combined = [
        ...current.searchedSongs,
        ...page.items.where((s) => seenIds.add(s.vId)),
      ];
      emit(SongsResultState(
        query: current.query,
        searchedSongs: combined,
        continuationToken: page.continuationToken,
        isLoadingMore: false,
      ));
    } catch (_) {
      emit(SongsResultState(
        query: current.query,
        searchedSongs: current.searchedSongs,
        continuationToken: current.continuationToken,
        isLoadingMore: false,
      ));
    }
  }
}
