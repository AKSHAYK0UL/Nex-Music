part of 'video_bloc.dart';

sealed class VideoState {}

final class VideoInitial extends VideoState {}

final class LoadingState extends VideoState {}

final class ErrorState extends VideoState {
  final String errorMessage;

  ErrorState({required this.errorMessage});
}

final class VideosResultState extends VideoState {
  final String query;
  final List<Songmodel> searchedVideo;
  final String? continuationToken;
  final bool isLoadingMore;

  VideosResultState({
    required this.searchedVideo,
    this.query = '',
    this.continuationToken,
    this.isLoadingMore = false,
  });
}
