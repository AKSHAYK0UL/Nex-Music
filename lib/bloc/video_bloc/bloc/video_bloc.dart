import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nex_music/model/songmodel.dart';
import 'package:nex_music/repository/home_repo/repository.dart';

part 'video_event.dart';
part 'video_state.dart';

class VideoBloc extends Bloc<VideoEvent, VideoState> {
  final Repository _repository;
  VideoBloc(this._repository) : super(VideoInitial()) {
    on<SearchInVideoEvent>(_searchInVideo);
    on<LoadMoreVideosEvent>(_loadMoreVideos);
    on<SetStateToInitialEvent>(_setStateToIntial);
  }
  //Set state to VideoInitial
  void _setStateToIntial(
      SetStateToInitialEvent event, Emitter<VideoState> emit) {
    emit(VideoInitial());
  }

  //search In video
  Future<void> _searchInVideo(
      SearchInVideoEvent event, Emitter<VideoState> emit) async {
    emit(LoadingState());
    try {
      final page = await _repository.searchVideoPage(event.inputText);
      emit(VideosResultState(
        query: event.inputText,
        searchedVideo: page.items,
        continuationToken: page.continuationToken,
      ));
    } catch (e) {
      emit(ErrorState(errorMessage: e.toString()));
    }
  }

  Future<void> _loadMoreVideos(
      LoadMoreVideosEvent event, Emitter<VideoState> emit) async {
    final current = state;
    if (current is! VideosResultState ||
        current.isLoadingMore ||
        current.continuationToken == null ||
        current.continuationToken!.isEmpty) {
      return;
    }

    emit(VideosResultState(
      query: current.query,
      searchedVideo: current.searchedVideo,
      continuationToken: current.continuationToken,
      isLoadingMore: true,
    ));

    try {
      final page = await _repository.searchVideoPage(
        current.query,
        continuationToken: current.continuationToken,
        minResults: 20,
      );
      final seenIds = current.searchedVideo.map((v) => v.vId).toSet();
      final combined = [
        ...current.searchedVideo,
        ...page.items.where((v) => seenIds.add(v.vId)),
      ];
      emit(VideosResultState(
        query: current.query,
        searchedVideo: combined,
        continuationToken: page.continuationToken,
        isLoadingMore: false,
      ));
    } catch (_) {
      emit(VideosResultState(
        query: current.query,
        searchedVideo: current.searchedVideo,
        continuationToken: current.continuationToken,
        isLoadingMore: false,
      ));
    }
  }
}
