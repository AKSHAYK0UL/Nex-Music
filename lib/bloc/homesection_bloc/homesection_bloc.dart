import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/helper_function/recommendation/recommendation.dart';
import 'package:nex_music/model/playlistmodel.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/repository/db_repository/db_repository.dart';
import 'package:nex_music/repository/home_repo/repository.dart';
import 'package:nex_music/secrets/think_key.dart';

part 'homesection_event.dart';
part 'homesection_state.dart';

class HomesectionBloc extends Bloc<HomesectionEvent, HomesectionState> {
  final Repository _repository;
  final DbRepository _dbRepository;
  final HiveDataBaseSingleton _hiveDataBaseSingleton;

  HomesectionBloc(
      this._repository, this._dbRepository, this._hiveDataBaseSingleton)
      : super(HomesectionInitial()) {
    on<GetHomeSectonDataEvent>(_getHomeSectionData);
    on<RefreshHomeSilentlyEvent>(_refreshHomeSilently);
  }

  Future<String> _resolveInputPrompt() async {
    if (_hiveDataBaseSingleton.recommendationStatus) {
      return await recommendationPrompt(_dbRepository)
          .catchError((_) => DEFAULT_PROMPT);
    }
    return DEFAULT_PROMPT;
  }

  Future<void> _getHomeSectionData(
      GetHomeSectonDataEvent event, Emitter<HomesectionState> emit) async {
    emit(LoadingState());
    try {
      final homeSectionData = await _repository.homeScreenSongsList(
        DEFAULT_PROMPT,
        inputPromptLoader: _resolveInputPrompt,
      );

      final playlistsSet = homeSectionData.playlist.toSet();

      emit(
        HomeSectionStateData(
          quickPicks: homeSectionData.quickPicks,
          homeSections: homeSectionData.homeSections,
          playlist: playlistsSet.toList(),
          albums: homeSectionData.albums,
          globalHitsPlaylists: homeSectionData.globalHitsPlaylists,
          trendingGloballyPlaylists: homeSectionData.trendingGloballyPlaylists,
          trendingPunjabiPlaylists: homeSectionData.trendingPunjabiPlaylists,
          trendingPunjabiAlbums: homeSectionData.trendingPunjabiAlbums,
          trendingHindiPlaylists: homeSectionData.trendingHindiPlaylists,
          trendingHindiAlbums: homeSectionData.trendingHindiAlbums,
          trendingEnglishPlaylists: homeSectionData.trendingEnglishPlaylists,
          trendingPhonkPlaylists: homeSectionData.trendingPhonkPlaylists,
          trendingPhonkAlbums: homeSectionData.trendingPhonkAlbums,
          trendingBrazilianPhonkPlaylists:
              homeSectionData.trendingBrazilianPhonkPlaylists,
          trendingBrazilianPhonkAlbums:
              homeSectionData.trendingBrazilianPhonkAlbums,
          nonstopPunjabiMashup: homeSectionData.nonstopPunjabiMashup,
          nonstopHindiMashup: homeSectionData.nonstopHindiMashup,
          nonstopEnglishMashup: homeSectionData.nonstopEnglishMashup,
        ),
      );
    } catch (e) {
      emit(
        ErrorState(
          errorMessage: e.toString(),
        ),
      );
    }
  }

  // Fetches fresh home data without emitting [LoadingState].
  // HomeScreen stays on its current content while the network call runs,
  // then swaps to the new data when it arrives — no splash, no flicker.
  Future<void> _refreshHomeSilently(
      RefreshHomeSilentlyEvent event, Emitter<HomesectionState> emit) async {
    try {
      final homeSectionData = await _repository.homeScreenSongsList(
        DEFAULT_PROMPT,
        inputPromptLoader: _resolveInputPrompt,
      );

      final playlistsSet = homeSectionData.playlist.toSet();

      emit(
        HomeSectionStateData(
          quickPicks: homeSectionData.quickPicks,
          homeSections: homeSectionData.homeSections,
          playlist: playlistsSet.toList(),
          albums: homeSectionData.albums,
          globalHitsPlaylists: homeSectionData.globalHitsPlaylists,
          trendingGloballyPlaylists: homeSectionData.trendingGloballyPlaylists,
          trendingPunjabiPlaylists: homeSectionData.trendingPunjabiPlaylists,
          trendingPunjabiAlbums: homeSectionData.trendingPunjabiAlbums,
          trendingHindiPlaylists: homeSectionData.trendingHindiPlaylists,
          trendingHindiAlbums: homeSectionData.trendingHindiAlbums,
          trendingEnglishPlaylists: homeSectionData.trendingEnglishPlaylists,
          trendingPhonkPlaylists: homeSectionData.trendingPhonkPlaylists,
          trendingPhonkAlbums: homeSectionData.trendingPhonkAlbums,
          trendingBrazilianPhonkPlaylists:
              homeSectionData.trendingBrazilianPhonkPlaylists,
          trendingBrazilianPhonkAlbums:
              homeSectionData.trendingBrazilianPhonkAlbums,
          nonstopPunjabiMashup: homeSectionData.nonstopPunjabiMashup,
          nonstopHindiMashup: homeSectionData.nonstopHindiMashup,
          nonstopEnglishMashup: homeSectionData.nonstopEnglishMashup,
        ),
      );
    } catch (_) {
      // Silent refresh — ignore the error. The existing home content
      // stays on screen. The user can pull-to-refresh if needed.
    }
  }
}
