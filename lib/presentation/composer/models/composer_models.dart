import 'package:flutter/material.dart';

// One previous message in the conversation history sent to the composer service.
class ComposerTurn {
  const ComposerTurn({required this.role, required this.content});

  // Use `user` or `assistant`.
  final String role;
  final String content;
}

class ComposerTrack {
  const ComposerTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.artworkColors,
    this.duration,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final List<Color> artworkColors;
  final String? duration;
}

class ComposerCollection {
  const ComposerCollection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.artworkColors,
    this.isAlbum = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<Color> artworkColors;
  final bool isAlbum;
}

class ComposerResult {
  const ComposerResult({
    required this.summary,
    required this.mood,
    required this.mixTitle,
    required this.mixSubtitle,
    required this.tags,
    required this.songs,
    required this.playlists,
    required this.albums,
    required this.mixArtworkColors,
    this.isPreview = false,
  });

  final String summary;
  final String mood;
  final String mixTitle;
  final String mixSubtitle;
  final List<String> tags;
  final List<ComposerTrack> songs;
  final List<ComposerCollection> playlists;
  final List<ComposerCollection> albums;
  final List<Color> mixArtworkColors;

  // Set to true when returning placeholder/demo catalogue data.
  final bool isPreview;
}

// Implement this interface to connect your AI backend and music catalogue.
abstract class ComposerService {
  Future<ComposerResult> compose({
    required String prompt,
    required List<ComposerTurn> conversation,
  });
}

class ChatMessage {
  const ChatMessage._({
    required this.isUser,
    required this.text,
    this.result,
    this.isLoading = false,
    this.isError = false,
  });

  factory ChatMessage.user(String text) =>
      ChatMessage._(isUser: true, text: text);

  factory ChatMessage.loading() =>
      const ChatMessage._(isUser: false, text: '', isLoading: true);

  factory ChatMessage.reply(ComposerResult result) =>
      ChatMessage._(isUser: false, text: '', result: result);

  factory ChatMessage.error(String text) =>
      ChatMessage._(isUser: false, text: text, isError: true);

  final bool isUser;
  final String text;
  final ComposerResult? result;
  final bool isLoading;
  final bool isError;
}
