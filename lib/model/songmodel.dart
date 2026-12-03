import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_ytmusic_api/types.dart';
import 'package:equatable/equatable.dart';

// class Songmodel extends Equatable {
//   final String vId;
//   final String songName;
//   final ArtistBasic artist;
//   final String thumbnail;
//   final String duration;
//   final Timestamp? timestamp;

//   const Songmodel({
//     required this.vId,
//     required this.songName,
//     required this.artist,
//     required this.thumbnail,
//     required this.duration,
//     this.timestamp,
//   });

//   // factory Songmodel.fromJson(Map<String, dynamic> json) {
//   //   return Songmodel(
//   //     vId: json["v_id"],
//   //     songName: json["song_name"],
//   //     artist: ArtistBasic.fromMap(json["artist"]),
//   //     thumbnail: json["thumbnail"],
//   //     duration: json["duration"],
//   //     timestamp:
//   //         json["timestamp"] != null ? json["timestamp"] as Timestamp : null,
//   //   );
//   // }

//   factory Songmodel.fromJson(Map<String, dynamic> json) {
//     Timestamp? ts;
//     if (json["timestamp"] != null) {
//       if (json["timestamp"] is String) {
//         ts = Timestamp.fromDate(DateTime.parse(json["timestamp"]));
//       } else if (json["timestamp"] is Timestamp) {
//         ts = json["timestamp"];
//       }
//     }

//     return Songmodel(
//       vId: json["v_id"],
//       songName: json["song_name"],
//       artist: ArtistBasic.fromMap(json["artist"]),
//       thumbnail: json["thumbnail"],
//       duration: json["duration"],
//       timestamp: ts,
//     );
//   }

//   // Map<String, dynamic> toJson() {
//   //   return {
//   //     "v_id": vId,
//   //     "song_name": songName,
//   //     "artist": {"name": artist.name, "artistId": artist.artistId},
//   //     "thumbnail": thumbnail,
//   //     "duration": duration,
//   //     "timestamp": timestamp,
//   //   };
//   // }

//   Map<String, dynamic> toJson() {
//     return {
//       "v_id": vId,
//       "song_name": songName,
//       "artist": {"name": artist.name, "artistId": artist.artistId},
//       "thumbnail": thumbnail,
//       "duration": duration,
//       "timestamp": timestamp?.toDate().toIso8601String(),
//     };
//   }

//   Songmodel copyWith({
//     String? vId,
//     String? songName,
//     ArtistBasic? artist,
//     String? thumbnail,
//     String? duration,
//   }) {
//     return Songmodel(
//       vId: vId ?? this.vId,
//       songName: songName ?? this.songName,
//       artist: artist ?? this.artist,
//       thumbnail: thumbnail ?? this.thumbnail,
//       duration: duration ?? this.duration,
//     );
//   }

//   @override
//   List<Object?> get props => [
//     vId,
//     songName,
//     artist,
//     thumbnail,
//     duration,
//     timestamp,
//   ];
// }

class Songmodel extends Equatable {
  final String vId;
  final String songName;
  final ArtistBasic artist;
  final String thumbnail;
  final String duration;
  final String? date;
  final int? views;
  final Timestamp? timestamp;

  final bool isLocal;
  final String? localFilePath;
  final String? audioFormat;

  const Songmodel({
    required this.vId,
    required this.songName,
    required this.artist,
    required this.thumbnail,
    required this.duration,
    this.date,
    this.views,
    this.timestamp,
    this.isLocal = false,
    this.localFilePath,
    this.audioFormat,
  });

  factory Songmodel.fromJson(Map<String, dynamic> json) {
    Timestamp? ts;
    if (json["timestamp"] != null) {
      if (json["timestamp"] is String) {
        try {
          ts = Timestamp.fromDate(DateTime.parse(json["timestamp"]));
        } catch (_) {}
      } else if (json["timestamp"] is Timestamp) {
        ts = json["timestamp"];
      } else if (json["timestamp"] is int) {
        final val = json["timestamp"] as int;
        if (val > 100000000000000) {
          ts = Timestamp.fromMicrosecondsSinceEpoch(val);
        } else {
          ts = Timestamp.fromMillisecondsSinceEpoch(val);
        }
      }
    }

    return Songmodel(
        vId: json["v_id"],
        songName: json["song_name"],
        artist: ArtistBasic.fromMap(json["artist"]),
        thumbnail: json["thumbnail"],
        duration: json["duration"],
        date: json["date"]?.toString(),
        views: (json["views"] as num?)?.toInt(),
        timestamp: ts,
        isLocal: json["isLocal"] ?? false,
        localFilePath: json["localFilePath"],
        audioFormat: json["audioformat"]);
  }

  Map<String, dynamic> toJson() {
    return {
      "v_id": vId,
      "song_name": songName,
      "artist": {"name": artist.name, "artistId": artist.artistId},
      "thumbnail": thumbnail,
      "duration": duration,
      "date": date,
      "views": views,
      "timestamp": timestamp?.toDate().toIso8601String(),
      "isLocal": isLocal,
      "localFilePath": localFilePath,
      "audioformat": audioFormat,
    };
  }

  String forRecommendation() {
    return artist.name.trim();
  }

  Songmodel copyWith({
    String? vId,
    String? songName,
    ArtistBasic? artist,
    String? thumbnail,
    String? duration,
    String? date,
    int? views,
    Timestamp? timestamp,
    bool? isLocal,
    String? localFilePath,
    String? audioFormat,
  }) {
    return Songmodel(
      vId: vId ?? this.vId,
      songName: songName ?? this.songName,
      artist: artist ?? this.artist,
      thumbnail: thumbnail ?? this.thumbnail,
      duration: duration ?? this.duration,
      date: date ?? this.date,
      views: views ?? this.views,
      timestamp: timestamp ?? this.timestamp,
      isLocal: isLocal ?? this.isLocal,
      localFilePath: localFilePath ?? this.localFilePath,
      audioFormat: audioFormat ?? this.audioFormat,
    );
  }

  @override
  List<Object?> get props => [
        vId,
        songName,
        artist,
        thumbnail,
        duration,
        date,
        views,
        timestamp,
        isLocal,
        localFilePath,
        audioFormat,
      ];
}
