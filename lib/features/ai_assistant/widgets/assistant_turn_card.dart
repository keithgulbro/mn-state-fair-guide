import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/fair_colors.dart';
import '../../../services/intent_engine.dart';
import '../conversation_notifier.dart';

/// A single chat exchange: the user's question + the assistant's answer
/// + a row of action chips.
///
/// Visual rules:
///   - The user's question is a small right-aligned pill (the "what you
///     said" anchor).
///   - The assistant's reply is a left-aligned card with a barn-red top
///     accent so it reads as the focal moment of the exchange.
///   - A confidence indicator badges the card when the engine flagged a
///     low-confidence answer.
class AssistantTurnCard extends StatelessWidget {
  const AssistantTurnCard({
    super.key,
    required this.turn,
    required this.onAction,
    required this.onReadAgain,
  });

  final ConversationTurn turn;
  final void Function(AssistantAction action) onAction;
  final VoidCallback onReadAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = turn.result;
    final lowConfidence = result.confidence < 0.3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // User's question bubble (right-aligned).
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.82,
            ),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(
              turn.userUtterance,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Assistant reply.
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 3,
                    color: lowConfidence
                        ? FairColors.warning
                        : FairColors.barnRed,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Symbols.assistant_rounded,
                            size: 22,
                            color: scheme.primary,
                            fill: 1,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _RichText(
                              markdown: result.richAnswer,
                              baseStyle: theme.textTheme.bodyLarge,
                            ),
                          ),
                        ],
                      ),
                      if (result.actions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in result.actions)
                              _actionChip(context, a),
                          ],
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Read the answer out loud again',
                            child: TextButton.icon(
                              onPressed: onReadAgain,
                              icon: const Icon(
                                Symbols.volume_up_rounded,
                                size: 18,
                              ),
                              label: const Text('Read it again'),
                              style: TextButton.styleFrom(
                                foregroundColor: scheme.onSurfaceVariant,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                minimumSize: const Size(0, 48),
                                tapTargetSize:
                                    MaterialTapTargetSize.padded,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatTime(turn.timestamp),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _actionChip(BuildContext context, AssistantAction a) {
    final scheme = Theme.of(context).colorScheme;
    IconData icon;
    switch (a.kind) {
      case 'show_on_map':
        icon = Symbols.map_rounded;
      case 'open_directions':
        icon = Symbols.directions_walk_rounded;
      case 'open_url':
        icon = Symbols.open_in_new_rounded;
      case 'open_menu':
        icon = Symbols.restaurant_menu_rounded;
      case 'search_instead':
        icon = Symbols.travel_explore_rounded;
      default:
        icon = Symbols.bolt_rounded;
    }
    return ActionChip(
      onPressed: () => onAction(a),
      avatar: Icon(icon, size: 18, color: scheme.primary),
      label: Text(a.label),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      backgroundColor: scheme.surfaceContainerHigh,
    );
  }

  String _formatTime(DateTime d) {
    final h = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final m = d.minute.toString().padLeft(2, '0');
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ap';
  }
}

/// A miniature Markdown renderer — covers exactly the subset the intent
/// engine emits (`**bold**`, `_italic_`, bullet list lines, blank-line
/// paragraphs). Avoids pulling in `flutter_markdown` for one feature.
class _RichText extends StatelessWidget {
  const _RichText({required this.markdown, required this.baseStyle});
  final String markdown;
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = baseStyle ?? theme.textTheme.bodyLarge!;
    final lines = markdown.split('\n');
    final widgets = <Widget>[];
    for (final line in lines) {
      if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 6));
        continue;
      }
      if (line.startsWith('- ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(bottom: 2, left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: base),
              Expanded(child: _renderInline(line.substring(2), base)),
            ],
          ),
        ));
      } else {
        widgets.add(_renderInline(line, base));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  Widget _renderInline(String line, TextStyle base) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|_[^_]+_)');
    var i = 0;
    for (final m in pattern.allMatches(line)) {
      if (m.start > i) {
        spans.add(TextSpan(text: line.substring(i, m.start)));
      }
      final tok = m.group(0)!;
      if (tok.startsWith('**')) {
        spans.add(TextSpan(
          text: tok.substring(2, tok.length - 2),
          style: base.copyWith(fontWeight: FontWeight.w700),
        ));
      } else {
        spans.add(TextSpan(
          text: tok.substring(1, tok.length - 1),
          style: base.copyWith(fontStyle: FontStyle.italic),
        ));
      }
      i = m.end;
    }
    if (i < line.length) spans.add(TextSpan(text: line.substring(i)));
    return Text.rich(TextSpan(style: base, children: spans));
  }
}
