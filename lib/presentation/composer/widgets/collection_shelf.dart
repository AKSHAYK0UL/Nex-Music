import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/models/composer_models.dart';
import 'package:nex_music/presentation/composer/widgets/artwork.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

//Horizontal scrolling shelf of playlist or album cards.
class CollectionShelf extends StatelessWidget {
  const CollectionShelf({
    super.key,
    required this.items,
    required this.onOpen,
  });

  final List<ComposerCollection> items;
  final ValueChanged<ComposerCollection> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 13),
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: 137,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onOpen(item),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ComposerArtwork(
                      colors: item.artworkColors,
                      size: 137,
                      radius: 13,
                      icon: item.isAlbum
                          ? Icons.album_rounded
                          : Icons.queue_music_rounded,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.label,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.secondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
