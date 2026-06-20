import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/fair_colors.dart';
import '../../../data/models/building.dart';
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
class AssistantTurnCard extends ConsumerWidget {
  const AssistantTurnCard({
    super.key,
    required this.turn,
    required this.onAction,
    required this.onReadAgain,
    this.ttsEnabled = true,
  });

  final ConversationTurn turn;
  final void Function(AssistantAction action) onAction;
  final VoidCallback onReadAgain;

  /// Whether text-to-speech is on. When off, the "Read it again" control is
  /// hidden (a Deaf or quiet-mode user has no use for it) while the timestamp
  /// stays in place.
  final bool ttsEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final result = turn.result;
    final lowConfidence = result.confidence < 0.3;

    // When the assistant resolved a *single* building, we render a
    // dedicated "Show on map" follow-up button that hands off through
    // [MapFocusNotifier]. This gives the map screen the full Building
    // object (footprint, alt names, accessibility flags) instead of just
    // an id, so it can draw the polygon + halo immediately on arrival.
    final buildings = result.entities.whereType<Building>().toList();
    final Building? singleBuilding =
        buildings.length == 1 ? buildings.first : null;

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
                          if (lowConfidence) ...[
                            const SizedBox(width: 8),
                            Tooltip(
                              message:
                                  'Not sure about this — try searching instead',
                              child: Icon(
                                Symbols.info_rounded,
                                size: 16,
                                color: FairColors.warning,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (singleBuilding != null) ...[
                        const SizedBox(height: 12),
                        _ShowOnMapFollowUp(
                          building: singleBuilding,
                          onTap: () =>
                              _handoffToMap(context, singleBuilding),
                        ),
                      ],
                      if (_visibleActions(result.actions, singleBuilding)
                          .isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in _visibleActions(
                                result.actions, singleBuilding))
                              _actionChip(context, a),
                          ],
                        ),
                      ],
                      const SizedBox(height: 4),
                      if (ttsEnabled)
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
                        )
                      else
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            _formatTime(turn.timestamp),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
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

  /// Filter the engine-supplied actions for what the UI should still
  /// render as chips. When a single building gets its own follow-up
  /// button, suppress the duplicate `show_on_map` chip so we don't ship
  /// two buttons labeled "Show on map".
  List<AssistantAction> _visibleActions(
    List<AssistantAction> actions,
    Building? singleBuilding,
  ) {
    if (singleBuilding == null) return actions;
    return actions.where((a) => a.kind != 'show_on_map').toList();
  }

  void _handoffToMap(BuildContext context, Building b) {
    // Switch the Map shell branch in place via go(). Pushing the /map branch
    // route re-instantiates the StatefulShellRoute and duplicates its
    // per-branch navigator GlobalKeys (a keyReservation crash); go() spotlights
    // the building via the focus query param and keeps the nav bar in sync.
    context.go('/map?focus=${b.id}');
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

/// The dedicated "Show on map" CTA rendered for single-building answers.
/// Unlike the generic action chip, this one hands the full [Building]
/// object to [MapFocusNotifier] before navigating, so the map screen can
/// draw the polygon + halo + walking polyline immediately on arrival.
class _ShowOnMapFollowUp extends StatelessWidget {
  const _ShowOnMapFollowUp({
    required this.building,
    required this.onTap,
  });

  final Building building;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Show ${building.name} on the map',
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.tonalIcon(
          onPressed: onTap,
          icon: const Icon(Symbols.map_rounded, size: 20),
          label: const Text('Show on map'),
          style: FilledButton.styleFrom(
            backgroundColor: FairColors.barnRed.withValues(alpha: 0.12),
            foregroundColor: scheme.onSurface,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.centerLeft,
          ),
        ),
      ),
    );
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
