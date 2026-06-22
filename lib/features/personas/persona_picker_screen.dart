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
class PersonaPickerScreen extends ConsumerWidget {
  const PersonaPickerScreen({super.key, this.allowSkip = true});
  final bool allowSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final current = ref.watch(personaProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        title: const Text('Who\'s going to the fair?'),
        actions: [
          if (allowSkip)
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('Not now'),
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
                'How are you experiencing the fair?',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'We\'ll bubble the most relevant food, shows, and places to the top. You can change it later.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: Persona.all.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final p = Persona.all[i];
                    final selected = current?.id == p.id;
                    return _PersonaTile(
                      persona: p,
                      selected: selected,
                      onTap: () async {
                        await ref.read(personaProvider.notifier).select(p);
                        if (!context.mounted) return;
                        context.go('/');
                      },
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

class _PersonaTile extends StatelessWidget {
  const _PersonaTile({
    required this.persona,
    required this.selected,
    required this.onTap,
  });
  final Persona persona;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The persona accents are tuned for light mode (dark, muted hues). On
    // near-black dark surfaces they fall below AA, so lift toward white.
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.40), persona.color)
        : persona.color;
    return Semantics(
      button: true,
      selected: selected,
      label: '${persona.label}. ${persona.tagline}',
      child: FairCard(
        onTap: onTap,
        categoryColor: accent,
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(persona.icon, color: accent, size: 30),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(persona.label, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    persona.tagline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Symbols.check_circle_rounded
                  : Symbols.chevron_right_rounded,
              color: selected ? accent : scheme.onSurfaceVariant,
              size: 28,
              fill: selected ? 1 : 0,
            ),
          ],
        ),
      ),
    );
  }
}
