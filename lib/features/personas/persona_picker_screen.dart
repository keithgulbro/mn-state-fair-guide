import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/widgets/widgets.dart';
import 'persona.dart';
import 'persona_notifier.dart';

/// First-run + settings entry point for picking a persona.
///
/// Layout philosophy: oversized, low-density tiles so users with low
/// literacy or low vision can identify their match by icon + color + tag.
/// Each tile is a single, deliberate decision — big tap area, persona
/// color as a soft tint, and an optional "Tell me more" expander that
/// previews the actual search hints the user will see after picking.
class PersonaPickerScreen extends ConsumerStatefulWidget {
  const PersonaPickerScreen({super.key, this.allowSkip = true});
  final bool allowSkip;

  @override
  ConsumerState<PersonaPickerScreen> createState() =>
      _PersonaPickerScreenState();
}

class _PersonaPickerScreenState extends ConsumerState<PersonaPickerScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _tileKeys = {
    for (final p in Persona.all) p.id: GlobalKey(),
  };
  String? _pendingId;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onPersonaTapped(Persona p) async {
    // 1) Mark this tile as "selected, animating in" so its check badge
    //    pops before we navigate away.
    setState(() => _pendingId = p.id);
    // 2) Smooth-scroll so the freshly-selected tile is fully visible —
    //    on a 4-inch screen the lower tiles can otherwise be half-clipped.
    final ctx = _tileKeys[p.id]?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: 0.2,
      );
    }
    // 3) Let the check-badge animation play, then persist + navigate.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    await ref.read(personaProvider.notifier).select(p);
    if (!mounted) return;
    _leave();
  }

  void _leave() {
    // canPop ? pop : go('/') — keeps the back stack honest when the
    // picker is reached via Settings, while still landing on Today if
    // we're the first route (first-run).
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final current = ref.watch(personaProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        leading: BackButton(onPressed: _leave),
        title: const Text('Who\'s going to the fair?'),
        actions: [
          if (widget.allowSkip)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _leave,
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 32),
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    child: const Text('Not now'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      'Choose later in Settings',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color:
                            scheme.onSurfaceVariant.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pick what fits you best.',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'We\'ll bubble the most relevant food, shows, and places to the top. Tap "Tell me more" on any tile for examples — you can change it later.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.separated(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  itemCount: Persona.all.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final p = Persona.all[i];
                    final selected =
                        _pendingId == p.id || current?.id == p.id;
                    return _PersonaTile(
                      key: _tileKeys[p.id],
                      persona: p,
                      selected: selected,
                      onTap: () => _onPersonaTapped(p),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single persona row. Tap area is the entire tile (min 76pt high) so
/// it clears the WCAG 2.5.5 / Material 48dp threshold even before the
/// "Tell me more" expander is opened.
class _PersonaTile extends StatefulWidget {
  const _PersonaTile({
    super.key,
    required this.persona,
    required this.selected,
    required this.onTap,
  });
  final Persona persona;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_PersonaTile> createState() => _PersonaTileState();
}

class _PersonaTileState extends State<_PersonaTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persona = widget.persona;
    final selected = widget.selected;
    final friendlyTag = _friendlyTagline(persona);

    return Semantics(
      button: true,
      selected: selected,
      label: '${persona.label}. $friendlyTag',
      hint: _expanded
          ? 'Examples shown. Double-tap to choose.'
          : 'Double-tap to choose, or expand for examples.',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: persona.color.withValues(alpha: 0.22),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: FairCard(
          onTap: widget.onTap,
          categoryColor: persona.color,
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Main row. min 76pt keeps the tap target chunky and well
              // above the 48dp Material / WCAG 2.5.5 minimum.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 76),
                child: Padding(
                  // Left padding 18 leaves room for the FairCard category
                  // stripe (4pt) without crowding the icon puddle.
                  padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Persona-color "puddle" behind the icon. The
                      // outline color deepens when selected so the
                      // selected state reads with or without the badge.
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: persona.color.withValues(
                              alpha: selected ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: persona.color.withValues(
                                alpha: selected ? 0.55 : 0.25),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          persona.icon,
                          color: persona.color,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              persona.label,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              friendlyTag,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SelectedBadge(
                        selected: selected,
                        color: persona.color,
                      ),
                    ],
                  ),
                ),
              ),
              // "Tell me more" hairline expander. Its onTap is independent
              // of the row's onTap so toggling examples doesn't accidentally
              // commit the persona.
              _ExpanderRow(
                expanded: _expanded,
                color: persona.color,
                onToggle: () => setState(() => _expanded = !_expanded),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity, height: 0),
                secondChild: _HintsPanel(
                  hints: persona.searchHints,
                  color: persona.color,
                ),
                crossFadeState: _expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 220),
                sizeCurve: Curves.easeOutCubic,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rewrites the model's terse tagline into a warmer "I'm here for…"
/// voice for the picker only. We keep `persona.tagline` untouched so
/// Settings and the Ask hero stay consistent with their existing copy.
String _friendlyTagline(Persona p) {
  switch (p.id) {
    case 'explorer':
      return 'It\'s my first fair — show me the must-dos.';
    case 'foodie':
      return 'I\'m here for the new foods and the classics.';
    case 'family':
      return 'I\'ve got little ones in tow — keep us busy and close.';
    case 'teen':
      return 'Midway, new food on a stick, repeat.';
    case 'livestock':
      return 'Take me to the barns, the rings, and the ribbons.';
    case 'music':
      return 'I want tonight\'s show — Grandstand and free stages.';
    case 'accessibility':
      return 'Show me what\'s easy to get to and what\'s quiet.';
    default:
      return p.tagline;
  }
}

/// Animated check badge — scales in when the user picks a persona so
/// they get an unmistakable "yes, you picked this" beat before the
/// picker dismisses.
class _SelectedBadge extends StatelessWidget {
  const _SelectedBadge({required this.selected, required this.color});
  final bool selected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: selected
          ? Container(
              key: const ValueKey('selected'),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Symbols.check_rounded,
                color: Colors.white,
                size: 20,
                weight: 700,
              ),
            )
          : Icon(
              Symbols.chevron_right_rounded,
              key: const ValueKey('chevron'),
              color: scheme.onSurfaceVariant,
              size: 24,
            ),
    );
  }
}

/// The "Tell me more" toggle row. Hairline divider above so it reads as
/// a secondary action that belongs to the tile but isn't the primary
/// commit. Wrapped in its own Material so the splash doesn't bleed
/// through the parent FairCard's ink.
class _ExpanderRow extends StatelessWidget {
  const _ExpanderRow({
    required this.expanded,
    required this.color,
    required this.onToggle,
  });
  final bool expanded;
  final Color color;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(
          height: 1,
          thickness: 1,
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    expanded
                        ? Symbols.expand_less_rounded
                        : Symbols.expand_more_rounded,
                    size: 18,
                    color: color,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    expanded ? 'Hide examples' : 'Tell me more',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (!expanded)
                    Text(
                      'see what I\'d see',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Preview-chip panel shown under a persona when expanded — each chip is
/// a real searchHint so the user can see, in plain English, "if I pick
/// this I'll see things like 'Sweet Martha's cookies'."
class _HintsPanel extends StatelessWidget {
  const _HintsPanel({required this.hints, required this.color});
  final List<String> hints;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You\'ll see things like…',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in hints)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: color.withValues(alpha: 0.30),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    h,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
