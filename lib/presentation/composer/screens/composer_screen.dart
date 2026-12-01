import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:nex_music/core/ui_component/collapsing_title_sliver_app_bar.dart';
import 'package:nex_music/presentation/composer/models/composer_models.dart';
import 'package:nex_music/presentation/composer/services/mock_composer_service.dart';
import 'package:nex_music/presentation/composer/widgets/chat_messages.dart';
import 'package:nex_music/presentation/composer/widgets/composer_input_bar.dart';
import 'package:nex_music/presentation/composer/widgets/composer_palette.dart';
import 'package:nex_music/presentation/composer/widgets/composer_reply.dart';
import 'package:nex_music/presentation/composer/widgets/empty_state.dart';


class ComposerScreen extends StatefulWidget {
  const ComposerScreen({
    super.key,
    this.service,
    this.onPlayTrack,
    this.onOpenCollection,
  });

  final ComposerService? service;

  final ValueChanged<ComposerTrack>? onPlayTrack;

  final ValueChanged<ComposerCollection>? onOpenCollection;

  @override
  State<ComposerScreen> createState() => _ComposerScreenState();
}

class _ComposerScreenState extends State<ComposerScreen> {
  late final ComposerService _service;
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _latestReplyKey = GlobalKey();
  final List<ChatMessage> _messages = [];

  String? _playingId;
  int _conversationGeneration = 0;

  bool get _busy => _messages.isNotEmpty && _messages.last.isLoading;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? MockComposerService();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<ComposerTurn> _conversationHistory() {
    final turns = <ComposerTurn>[];

    for (final message in _messages) {
      if (message.isLoading || message.isError) continue;

      if (message.isUser) {
        turns.add(ComposerTurn(role: 'user', content: message.text));
      } else if (message.result != null) {
        final result = message.result!;
        turns.add(
          ComposerTurn(
            role: 'assistant',
            content: '${result.summary} Mood: ${result.mood}. '
                'Tags: ${result.tags.join(', ')}.',
          ),
        );
      }
    }

    return turns;
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _busy) return;

    HapticFeedback.lightImpact();
    _controller.clear();

    final history = _conversationHistory();
    final requestGeneration = _conversationGeneration;

    setState(() {
      _messages
        ..add(ChatMessage.user(text))
        ..add(ChatMessage.loading());
    });
    _scrollToEnd();

    try {
      final result = await _service.compose(
        prompt: text,
        conversation: history,
      );

      if (!mounted || requestGeneration != _conversationGeneration) return;
      setState(() {
        _messages.removeLast();
        _messages.add(ChatMessage.reply(result));
      });
      _scrollToLatestReply();
    } catch (_) {
      if (!mounted || requestGeneration != _conversationGeneration) return;
      setState(() {
        _messages.removeLast();
        _messages.add(
          ChatMessage.error(
            "I couldn't put that mix together just now. Please try again.",
          ),
        );
      });
      _scrollToEnd();
    }
  }

  void _startNewConversation() {
    HapticFeedback.selectionClick();
    _conversationGeneration++;
    setState(() {
      _messages.clear();
      _playingId = null;
    });
    _controller.clear();
    _focus.unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _playTrack(ComposerTrack track) {
    HapticFeedback.selectionClick();
    setState(() => _playingId = track.id);
    widget.onPlayTrack?.call(track);
  }

  void _openCollection(ComposerCollection collection) {
    HapticFeedback.selectionClick();
    widget.onOpenCollection?.call(collection);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _scrollToLatestReply() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _latestReplyKey.currentContext;
      if (context == null || !mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.08,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = ComposerPalette.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _focus.unfocus,
        child: Column(
          children: [
            Expanded(
              child: CustomScrollView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  CollapsingTitleSliverAppBar(
                    title: 'Composer',
                    backLabel: 'Library',
                    onBackTap: () => Navigator.of(context).pop(),
                    expandedBarHeight: 110.0,
                    backgroundColor: palette.background,
                    actions: [
                      if (_messages.isNotEmpty)
                        IconButton(
                          tooltip: 'New conversation',
                          onPressed: _startNewConversation,
                          icon: const Icon(
                            Icons.add_comment_outlined,
                            size: 21,
                          ),
                          color: ComposerPalette.accent,
                        ),
                    ],
                  ),
                  if (_messages.isEmpty)
                    SliverToBoxAdapter(
                      child: ComposerEmptyState(onPick: _send),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 20, bottom: 32),
                      sliver: SliverList.separated(
                        itemCount: _messages.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 22),
                        itemBuilder: (context, index) {
                          final message = _messages[index];

                          if (message.isUser) {
                            return UserBubble(text: message.text);
                          }
                          if (message.isLoading) {
                            return const LoadingMessage();
                          }
                          if (message.isError) {
                            return ErrorMessage(text: message.text);
                          }

                          final isLatest = index == _messages.length - 1;
                          return KeyedSubtree(
                            key: isLatest ? _latestReplyKey : null,
                            child: ComposerReply(
                              result: message.result!,
                              playingId: _playingId,
                              onPlay: _playTrack,
                              onOpenCollection: _openCollection,
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            ComposerInputBar(
              controller: _controller,
              focusNode: _focus,
              busy: _busy,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}
