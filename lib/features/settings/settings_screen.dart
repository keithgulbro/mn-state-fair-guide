import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';
import '../personas/persona.dart';
import '../personas/persona_notifier.dart';

/// Accessibility + preferences hub. Surfaces the persona, lets users
/// open the picker, and links out to the official site, accessibility
/// services page, and lost-and-found info.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persona = ref.watch(personaProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: scheme.surface,
        leading: IconButton(
          tooltip: 'Back to home',
          icon: const Icon(Symbols.arrow_back_rounded),
          onPressed: () => context.go('/'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SectionHeader(
            title: 'You',
            subtitle: 'Tune what shows up on your home screen.',
          ),
          const SizedBox(height: 8),
          _PersonaRow(persona: persona),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Help',
            subtitle: 'Resources at the fair.',
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.accessible_rounded,
            label: 'Accessibility services',
            url: 'https://www.mnstatefair.org/guides/accessibility/',
            color: FairColors.pineGreen,
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.help_center_rounded,
            label: 'Lost and found',
            url: 'https://www.mnstatefair.org/general-info/lost-and-found/',
            color: FairColors.lakeBlue,
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.medical_services_rounded,
            label: 'First aid + 911',
            url: 'https://www.mnstatefair.org/general-info/first-aid/',
            color: FairColors.danger,
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'About',
            subtitle: 'How this app was made.',
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.language_rounded,
            label: 'Official Fair website',
            url: FairConstants.officialUrl,
            color: FairColors.barnRed,
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.map_rounded,
            label: 'Official 2026 fairgrounds map',
            url:
                'https://assets.mnstatefair.org/pdf/26-MSF-NFE-Map-public.pdf',
            color: FairColors.lakeBlue,
          ),
          const SizedBox(height: 16),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  const MnMotif(size: Size(80, 48)),
                  const SizedBox(height: 8),
                  Text(
                    'Made for fairgoers, with love from Minnesota.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Map data © OpenStreetMap contributors',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonaRow extends StatelessWidget {
  const _PersonaRow({required this.persona});
  final Persona? persona;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = persona;
    if (p == null) {
      return FairCard(
        onTap: () => GoRouter.of(context).go('/persona'),
        categoryColor: FairColors.barnRed,
        child: Row(
          children: [
            const Icon(Symbols.tune_rounded, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pick your fair vibe',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Tell us a little about what you like and we\'ll bubble up the rest.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Symbols.chevron_right_rounded, size: 28),
          ],
        ),
      );
    }
    return FairCard(
      onTap: () => GoRouter.of(context).go('/persona'),
      categoryColor: p.color,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(p.icon, color: p.color, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.label, style: theme.textTheme.titleMedium),
                Text(
                  p.tagline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Symbols.tune_rounded, size: 22),
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.label,
    required this.url,
    required this.color,
  });
  final IconData icon;
  final String label;
  final String url;
  final Color color;

  Future<void> _open() async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FairCard(
      onTap: () { _open(); },
      categoryColor: color,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: theme.textTheme.titleMedium),
          ),
          Icon(
            Symbols.arrow_outward_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
