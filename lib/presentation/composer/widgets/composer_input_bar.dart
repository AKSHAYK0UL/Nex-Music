import 'package:flutter/material.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';

// The sticky bottom bar with the text field and send button.
class ComposerInputBar extends StatelessWidget {
  const ComposerInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.busy,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool busy;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Container(
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(
          top: BorderSide(color: palette.separator, width: 0.65),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(
                      color: palette.separator.withValues(alpha: 0.65),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 14,
                          right: 9,
                          bottom: 13,
                        ),
                        child: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: palette.secondary,
                          size: 19,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: controller,
                          focusNode: focusNode,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: onSend,
                          cursorColor: ComposerPalette.accent,
                          style: TextStyle(
                            color: palette.label,
                            fontSize: 14,
                            height: 1.35,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: "Tell me what you're in the mood for\u2026",
                            hintStyle: TextStyle(
                              color: palette.tertiary,
                              fontSize: 13,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, child) {
                  final enabled = value.text.trim().isNotEmpty && !busy;

                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: enabled ? ComposerPalette.accent : palette.fill,
                      shape: BoxShape.circle,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: enabled ? () => onSend(controller.text) : null,
                        customBorder: const CircleBorder(),
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: enabled ? Colors.white : palette.tertiary,
                          size: 22,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
