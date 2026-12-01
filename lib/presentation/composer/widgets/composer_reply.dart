import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/models/composer_models.dart';
import 'package:nex_music/presentation/composer/widgets/collection_shelf.dart';
import 'package:nex_music/presentation/composer/widgets/composer_mark.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';
import 'package:nex_music/presentation/composer/widgets/featured_mix_card.dart';
import 'package:nex_music/presentation/composer/widgets/section_heading.dart';
import 'package:nex_music/presentation/composer/widgets/song_tile.dart';

// The full AI response card rendered for each assistant turn.
class ComposerReply extends StatelessWidget {
  const ComposerReply({
    super.key,
    required this.result,
    required this.playingId,
    required this.onPlay,
    required this.onOpenCollection,
  });

  final ComposerResult result;
  final String? playingId;
  final ValueChanged<ComposerTrack> onPlay;
  final ValueChanged<ComposerCollection> onOpenCollection;

  Widget _pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);
    final firstTrack = result.songs.isNotEmpty ? result.songs.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pad(
          Row(
            children: [
              const ComposerMark(size: 31),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Composer',
                    style: TextStyle(
                      color: palette.label,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'YOUR MUSIC COMPANION',
                    style: TextStyle(
                      color: palette.tertiary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.85,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (result.isPreview) const PreviewLabel(),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _pad(
          Text(
            result.summary,
            style: TextStyle(
              color: palette.label,
              fontSize: 15,
              height: 1.48,
            ),
          ),
        ),
        const SizedBox(height: 13),
        _pad(
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final tag in result.tags) MoodTag(text: tag),
            ],
          ),
        ),
        const SizedBox(height: 19),
        _pad(
          FeaturedMixCard(
            title: result.mixTitle,
            subtitle: result.mixSubtitle,
            mood: result.mood,
            colors: result.mixArtworkColors,
            onPlay: firstTrack == null ? null : () => onPlay(firstTrack),
            onShuffle: result.songs.isEmpty
                ? null
                : () {
                    final shuffled = List<ComposerTrack>.of(result.songs)
                      ..shuffle(math.Random());
                    onPlay(shuffled.first);
                  },
          ),
        ),
        const SizedBox(height: 27),
        _pad(
          SectionHeading(
            title: 'Songs for this mood',
            detail: '${result.songs.length} picks',
          ),
        ),
        const SizedBox(height: 9),
        if (result.songs.isEmpty)
          _pad(
            Text(
              'No songs were returned for this mix yet.',
              style: TextStyle(color: palette.secondary, fontSize: 13),
            ),
          )
        else
          for (var i = 0; i < result.songs.length; i++) ...[
            SongTile(
              track: result.songs[i],
              isPlaying: playingId == result.songs[i].id,
              onTap: () => onPlay(result.songs[i]),
            ),
            if (i != result.songs.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 88, right: 20),
                child: Divider(
                  height: 1,
                  thickness: 0.5,
                  color: palette.separator,
                ),
              ),
          ],
        if (result.playlists.isNotEmpty) ...[
          const SizedBox(height: 27),
          _pad(
            const SectionHeading(
              title: 'Playlists',
              detail: 'Made for this mood',
            ),
          ),
          const SizedBox(height: 12),
          CollectionShelf(items: result.playlists, onOpen: onOpenCollection),
        ],
        if (result.albums.isNotEmpty) ...[
          const SizedBox(height: 27),
          _pad(
            const SectionHeading(
              title: 'Albums to explore',
              detail: 'Keep listening',
            ),
          ),
          const SizedBox(height: 12),
          CollectionShelf(items: result.albums, onOpen: onOpenCollection),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

// "SAMPLE DATA" badge shown when [ComposerResult.isPreview] is true.
class PreviewLabel extends StatelessWidget {
  const PreviewLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        'SAMPLE DATA',
        style: TextStyle(
          color: palette.secondary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.65,
        ),
      ),
    );
  }
}

// Mood/tag pill used inside [ComposerReply].
class MoodTag extends StatelessWidget {
  const MoodTag({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: palette.accentWash,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: ComposerPalette.accent,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
