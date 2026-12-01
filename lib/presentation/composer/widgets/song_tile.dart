import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/models/composer_models.dart';
import 'package:nex_music/presentation/composer/widgets/artwork.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

// A single row in the song list inside a [ComposerReply].
class SongTile extends StatelessWidget {
  const SongTile({
    super.key,
    required this.track,
    required this.isPlaying,
    required this.onTap,
  });

  final ComposerTrack track;
  final bool isPlaying;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  ComposerArtwork(
                    colors: track.artworkColors,
                    size: 54,
                    radius: 10,
                  ),
                  if (isPlaying)
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.48),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.equalizer_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isPlaying ? ComposerPalette.accent : palette.label,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${track.artist} · ${track.album}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.secondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (track.duration != null)
                Text(
                  track.duration!,
                  style: TextStyle(
                    color: palette.tertiary,
                    fontSize: 10,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              const SizedBox(width: 8),
              Icon(
                isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_outline,
                color: isPlaying ? ComposerPalette.accent : palette.tertiary,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
