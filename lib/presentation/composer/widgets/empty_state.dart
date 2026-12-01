import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_music/presentation/composer/widgets/composer_mark.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

class PromptIdea {
  const PromptIdea({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.prompt,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String prompt;
}

// The initial screen shown before any conversation has started.
class ComposerEmptyState extends StatelessWidget {
  const ComposerEmptyState({super.key, required this.onPick});

  final ValueChanged<String> onPick;

  static const _ideas = <PromptIdea>[
    PromptIdea(
      icon: Icons.directions_car_filled_rounded,
      title: 'Long road trip',
      subtitle: 'Windows down, miles ahead',
      prompt:
          "I'm going on a long road trip. Build a soundtrack that starts mellow, gets upbeat and has great late-night songs.",
    ),
    PromptIdea(
      icon: Icons.auto_awesome_rounded,
      title: 'Feeling nostalgic',
      subtitle: 'Songs that bring it all back',
      prompt:
          "I'm feeling nostalgic. Suggest music that feels warm, familiar and a little bittersweet.",
    ),
    PromptIdea(
      icon: Icons.bolt_rounded,
      title: 'Need a lift',
      subtitle: 'Bright, feel-good energy',
      prompt: 'I need a mood boost. Give me upbeat, feel-good songs with great hooks.',
    ),
    PromptIdea(
      icon: Icons.nightlight_round,
      title: 'Late-night thoughts',
      subtitle: 'Slow and atmospheric',
      prompt:
          "It's a quiet late night. Recommend mellow, atmospheric music for thinking and unwinding.",
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ComposerMark(size: 48),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR PERSONAL MUSIC COMPANION',
                    style: TextStyle(
                      color: palette.secondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Here for the feeling.',
                    style: TextStyle(
                      color: palette.label,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'What should\nthis moment sound like?',
            style: TextStyle(
              color: palette.label,
              fontSize: 34,
              height: 1.08,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.35,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "Tell me how you feel, what you're doing, or where you're headed. "
            "We'll find the songs, playlists and albums to match.",
            style: TextStyle(
              color: palette.secondary,
              fontSize: 15,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 30),
          Row(
            children: [
              Text(
                'START WITH A VIBE',
                style: TextStyle(
                  color: palette.secondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.05,
                ),
              ),
              const Spacer(),
              Icon(Icons.swipe_rounded, color: palette.tertiary, size: 15),
              const SizedBox(width: 5),
              Text(
                'OR JUST SAY ANYTHING',
                style: TextStyle(
                  color: palette.tertiary,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final idea in _ideas)
                    SizedBox(
                      width: tileWidth,
                      child: PromptTile(
                        idea: idea,
                        onTap: () => onPick(idea.prompt),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// A single tappable idea card on the empty state.
class PromptTile extends StatelessWidget {
  const PromptTile({super.key, required this.idea, required this.onTap});

  final PromptIdea idea;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: 94,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(idea.icon, color: ComposerPalette.accent, size: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      idea.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.label,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      idea.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.secondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
