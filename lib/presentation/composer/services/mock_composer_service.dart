import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/models/composer_models.dart';

// Demo-only service. Replace with your real AI/catalogue implementation.
class MockComposerService implements ComposerService {
  static const _coral = <Color>[Color(0xFFFF7B76), Color(0xFFEF3D58)];
  static const _amber = <Color>[Color(0xFFFFC36B), Color(0xFFEF754B)];
  static const _blue = <Color>[Color(0xFF76B8E8), Color(0xFF5364C8)];
  static const _violet = <Color>[Color(0xFFB08AE8), Color(0xFF6754B8)];
  static const _mint = <Color>[Color(0xFF75CDB1), Color(0xFF278F88)];
  static const _pink = <Color>[Color(0xFFFF91B5), Color(0xFFB84C89)];

  @override
  Future<ComposerResult> compose({
    required String prompt,
    required List<ComposerTurn> conversation,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));

    final contextText = <String>[
      ...conversation.map((t) => t.content),
      prompt,
    ].join(' ').toLowerCase();

    final isRoadTrip = _containsAny(contextText,
        ['road trip', 'roadtrip', 'drive', 'highway', 'long ride', 'long drive']);
    final isRomantic = _containsAny(contextText,
        ['romantic', 'romance', 'love', 'date night', 'slow dance']);
    final isChill = _containsAny(contextText,
        ['chill', 'calm', 'relax', 'peaceful', 'rainy', 'soft']);
    final isEnergetic = _containsAny(contextText,
        ['party', 'dance', 'workout', 'gym', 'energy', 'hype']);
    final isNostalgic = _containsAny(contextText,
        ['nostalgic', 'throwback', 'old songs', 'memories', '90s', '2000s']);

    if (isRomantic) {
      return _buildResult(
        mood: 'Romantic',
        title: 'A little romance, mile by mile',
        subtitle: 'Warm vocals, slow grooves and songs to stay in the moment.',
        summary:
            "I'm leaning into something warm and intimate: smooth vocals, gentle rhythms and a little glow for the journey.",
        tags: const ['Romantic', 'Warm', 'Slow R&B'],
        colors: _pink,
        songs: const [
          ComposerTrack(
            id: 'romance-1',
            title: 'Soft Focus',
            artist: 'Mira Sol',
            album: 'Afterglow',
            artworkColors: _pink,
            duration: '3:42',
          ),
          ComposerTrack(
            id: 'romance-2',
            title: 'Stay a Little',
            artist: 'The Sunday Set',
            album: 'Almost Home',
            artworkColors: _coral,
            duration: '4:06',
          ),
          ComposerTrack(
            id: 'romance-3',
            title: 'Velvet Skies',
            artist: 'June Avenue',
            album: 'Blue Hour',
            artworkColors: _violet,
            duration: '3:51',
          ),
          ComposerTrack(
            id: 'romance-4',
            title: 'Slow Motion',
            artist: 'Arden Grey',
            album: 'Soft Edges',
            artworkColors: _amber,
            duration: '3:34',
          ),
        ],
      );
    }

    if (isChill) {
      return _buildResult(
        mood: 'Easygoing',
        title: 'Take the scenic route',
        subtitle: 'Low-key sounds for a slower, softer kind of day.',
        summary:
            "Let's keep the edges soft. I'd start with mellow textures and unhurried songs, then let the mood unfold naturally.",
        tags: const ['Chill', 'Dreamy', 'Unhurried'],
        colors: _blue,
        songs: const [
          ComposerTrack(
            id: 'chill-1',
            title: 'Somewhere Quiet',
            artist: 'Harbor Lights',
            album: 'Still Water',
            artworkColors: _blue,
            duration: '4:12',
          ),
          ComposerTrack(
            id: 'chill-2',
            title: 'Cloud Watching',
            artist: 'Lena Vale',
            album: 'Slow Days',
            artworkColors: _mint,
            duration: '3:58',
          ),
          ComposerTrack(
            id: 'chill-3',
            title: 'A Softer Place',
            artist: 'Northbound',
            album: 'Drift',
            artworkColors: _violet,
            duration: '4:21',
          ),
          ComposerTrack(
            id: 'chill-4',
            title: 'Blue on Blue',
            artist: 'Mira Sol',
            album: 'Afterglow',
            artworkColors: _blue,
            duration: '3:46',
          ),
        ],
      );
    }

    if (isEnergetic) {
      return _buildResult(
        mood: 'High energy',
        title: 'No skipping, just momentum',
        subtitle: 'Big hooks and bright beats to keep you moving.',
        summary:
            'You sound ready for a lift. This direction is upbeat and rhythm-forward, with enough variety to keep the energy moving.',
        tags: const ['Upbeat', 'Feel-good', 'High energy'],
        colors: _coral,
        songs: const [
          ComposerTrack(
            id: 'energy-1',
            title: 'Run the Night',
            artist: 'Kite Theory',
            album: 'Electric Summer',
            artworkColors: _coral,
            duration: '3:18',
          ),
          ComposerTrack(
            id: 'energy-2',
            title: 'Good to Go',
            artist: 'Milo West',
            album: 'Bright Side',
            artworkColors: _amber,
            duration: '2:59',
          ),
          ComposerTrack(
            id: 'energy-3',
            title: 'Full Volume',
            artist: 'Neon Arcade',
            album: 'After Hours',
            artworkColors: _violet,
            duration: '3:41',
          ),
          ComposerTrack(
            id: 'energy-4',
            title: 'Nothing Slows Us',
            artist: 'The Late Lanes',
            album: 'Open Road',
            artworkColors: _mint,
            duration: '3:27',
          ),
        ],
      );
    }

    if (isNostalgic) {
      return _buildResult(
        mood: 'Nostalgic',
        title: 'Back to the good part',
        subtitle: 'Familiar-feeling melodies and memory-lane favourites.',
        summary:
            "Let's make this feel like opening an old photo album: familiar melodies, warm production and a few songs that bring a memory back.",
        tags: const ['Nostalgic', 'Feel-good', 'Throwbacks'],
        colors: _amber,
        songs: const [
          ComposerTrack(
            id: 'memory-1',
            title: 'The Way We Were',
            artist: 'June Avenue',
            album: 'Postcards',
            artworkColors: _amber,
            duration: '3:55',
          ),
          ComposerTrack(
            id: 'memory-2',
            title: 'Summer on Repeat',
            artist: 'Milo West',
            album: 'Bright Side',
            artworkColors: _coral,
            duration: '3:31',
          ),
          ComposerTrack(
            id: 'memory-3',
            title: 'Old Photographs',
            artist: 'Lena Vale',
            album: 'Slow Days',
            artworkColors: _pink,
            duration: '4:03',
          ),
          ComposerTrack(
            id: 'memory-4',
            title: 'Backseat Dreams',
            artist: 'Northbound',
            album: 'Drift',
            artworkColors: _blue,
            duration: '3:47',
          ),
        ],
      );
    }

    return _buildResult(
      mood: isRoadTrip ? 'Made for the road' : 'Discovery mode',
      title: isRoadTrip
          ? 'The open-road soundtrack'
          : 'A mix with your name on it',
      subtitle: isRoadTrip
          ? 'Windows down, changing scenery and a soundtrack that keeps evolving.'
          : 'A little discovery, a little familiarity, and room for your next favourite.',
      summary: isRoadTrip
          ? "I'd give this drive a soundtrack with a gentle opening, a bright stretch for the open road and a few late-night favourites for the miles ahead."
          : "I've got a starting direction. Tell me a little more about the mood, artists or songs you love and I can narrow the recommendations down.",
      tags: isRoadTrip
          ? const ['Road trip', 'Feel-good', 'Indie pop', 'Late-night drive']
          : const ['Discover', 'Indie pop', 'Easy listening'],
      colors: _mint,
      songs: const [
        ComposerTrack(
          id: 'road-1',
          title: 'Windows Down',
          artist: 'The Late Lanes',
          album: 'Open Road',
          artworkColors: _mint,
          duration: '3:42',
        ),
        ComposerTrack(
          id: 'road-2',
          title: 'Golden Hour',
          artist: 'Maren Hale',
          album: 'Slow Burn',
          artworkColors: _amber,
          duration: '3:56',
        ),
        ComposerTrack(
          id: 'road-3',
          title: 'Neon Miles',
          artist: 'Solstice Club',
          album: 'After Hours',
          artworkColors: _violet,
          duration: '3:28',
        ),
        ComposerTrack(
          id: 'road-4',
          title: 'Highway Lights',
          artist: 'Nova Bay',
          album: 'Golden Hour',
          artworkColors: _coral,
          duration: '4:02',
        ),
        ComposerTrack(
          id: 'road-5',
          title: 'Stay Till Morning',
          artist: 'Ivy Monroe',
          album: 'Soft Landing',
          artworkColors: _blue,
          duration: '3:49',
        ),
      ],
    );
  }

  static bool _containsAny(String value, List<String> words) =>
      words.any(value.contains);

  ComposerResult _buildResult({
    required String mood,
    required String title,
    required String subtitle,
    required String summary,
    required List<String> tags,
    required List<Color> colors,
    required List<ComposerTrack> songs,
  }) {
    final isRoad = mood.toLowerCase().contains('road');
    final playlistPrefix = isRoad ? 'Drive' : mood;

    return ComposerResult(
      summary: summary,
      mood: mood,
      mixTitle: title,
      mixSubtitle: subtitle,
      tags: tags,
      songs: songs,
      mixArtworkColors: colors,
      isPreview: true,
      playlists: [
        ComposerCollection(
          id: 'playlist-1',
          title: isRoad ? 'Miles & Memories' : '$playlistPrefix Mix',
          subtitle: 'A Composer playlist',
          artworkColors: colors,
        ),
        ComposerCollection(
          id: 'playlist-2',
          title: isRoad ? 'After-dark Drive' : 'The Deeper Cut',
          subtitle: 'For the next chapter',
          artworkColors: _violet,
        ),
        ComposerCollection(
          id: 'playlist-3',
          title: isRoad ? 'Windows Down' : 'On Repeat',
          subtitle: 'More in this mood',
          artworkColors: _amber,
        ),
      ],
      albums: [
        ComposerCollection(
          id: 'album-1',
          title: songs[0].album,
          subtitle: songs[0].artist,
          artworkColors: songs[0].artworkColors,
          isAlbum: true,
        ),
        ComposerCollection(
          id: 'album-2',
          title: songs[1].album,
          subtitle: songs[1].artist,
          artworkColors: songs[1].artworkColors,
          isAlbum: true,
        ),
        ComposerCollection(
          id: 'album-3',
          title: songs[2].album,
          subtitle: songs[2].artist,
          artworkColors: songs[2].artworkColors,
          isAlbum: true,
        ),
      ],
    );
  }
}
