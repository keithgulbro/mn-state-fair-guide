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
import 'preferences.dart';

/// Accessibility + preferences hub. Surfaces the persona, lets users
/// open the picker, exposes display/motion/contrast knobs, and links out to
/// the official site, accessibility services page, and lost-and-found info.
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
          tooltip: 'Back',
          icon: const Icon(Symbols.arrow_back_rounded),
          onPressed: () {
            final router = GoRouter.of(context);
            if (router.canPop()) {
              router.pop();
            } else {
              router.go('/');
            }
          },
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
            title: 'Display & motion',
            subtitle: 'Make the app easier on your eyes and ears.',
          ),
          const SizedBox(height: 8),
          const _DisplayAndMotionGroup(),
          const SizedBox(height: 24),
          SectionHeader(title: 'Help', subtitle: 'Resources at the fair.'),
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
            url: 'https://www.mnstatefair.org/location/lost-and-found/',
            color: FairColors.lakeBlue,
          ),
          const SizedBox(height: 8),
          _LinkTile(
            icon: Symbols.medical_services_rounded,
            label: 'First aid + 911',
            url: 'https://www.mnstatefair.org/faq/health-and-safety/',
            color: FairColors.danger,
          ),
          const SizedBox(height: 24),
          SectionHeader(title: 'About', subtitle: 'How this app was made.'),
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
            url: 'https://assets.mnstatefair.org/pdf/26-MSF-NFE-Map-public.pdf',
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

/// Grouped tile container for the four accessibility knobs. Watches the
/// preferences notifier so each flip / drag updates immediately and persists
/// to SharedPreferences.
class _DisplayAndMotionGroup extends ConsumerWidget {
  const _DisplayAndMotionGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _TextSizeRow(
            value: prefs.textScale,
            onChanged: (v) => notifier.setTextScale(v).catchError((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not save setting')),
                );
              }
            }),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          SwitchListTile(
            secondary: const Icon(Symbols.motion_blur_rounded),
            title: const Text('Reduce motion'),
            subtitle: const Text(
              'Calmer transitions — no carousels auto-advancing.',
            ),
            value: prefs.reduceMotion,
            onChanged: (v) => notifier.setReduceMotion(v).catchError((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not save setting')),
                );
              }
            }),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          SwitchListTile(
            secondary: const Icon(Symbols.contrast_rounded),
            title: const Text('High contrast'),
            subtitle: const Text('Sharper outlines and stronger text colors.'),
            value: prefs.highContrast,
            onChanged: (v) => notifier.setHighContrast(v).catchError((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not save setting')),
                );
              }
            }),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          SwitchListTile(
            secondary: const Icon(Symbols.volume_up_rounded),
            title: const Text('Always read answers aloud'),
            subtitle: const Text(
              'AI assistant speaks every reply, even when you type.',
            ),
            value: prefs.alwaysAutoSpeak,
            onChanged: (v) => notifier.setAlwaysAutoSpeak(v).catchError((_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not save setting')),
                );
              }
            }),
          ),
        ],
      ),
    );
  }
}

/// Slider row for text scale + a tappable preview chip that renders sample
/// copy at the chosen multiplier so people can feel the change before
/// committing. Snaps to 0.05 increments between [AppPreferencesNotifier]'s
/// min/max bounds.
class _TextSizeRow extends StatefulWidget {
  const _TextSizeRow({required this.value, required this.onChanged});
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_TextSizeRow> createState() => _TextSizeRowState();
}

class _TextSizeRowState extends State<_TextSizeRow> {
  bool _previewActive = false;

  static const _min = AppPreferencesNotifier.minTextScale;
  static const _max = AppPreferencesNotifier.maxTextScale;
  // 0.85 → 1.60 in 0.05 steps = 15 divisions.
  static const _divisions = 15;

  double _snap(double v) {
    const step = 0.05;
    final snapped = (v / step).round() * step;
    return double.parse(snapped.toStringAsFixed(2));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final percent = (widget.value * 100).round();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Symbols.format_size_rounded, color: scheme.onSurfaceVariant),
              const SizedBox(width: 16),
              Expanded(
                child: Text('Text size', style: theme.textTheme.titleMedium),
              ),
              Text(
                '$percent%',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Slider(
            value: widget.value.clamp(_min, _max),
            min: _min,
            max: _max,
            divisions: _divisions,
            label: '$percent%',
            onChanged: (v) => widget.onChanged(_snap(v)),
          ),
          const SizedBox(height: 4),
          Semantics(
            button: true,
            label: 'Tap to preview text at $percent percent',
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _previewActive = !_previewActive),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      _previewActive
                          ? Symbols.visibility_rounded
                          : Symbols.touch_app_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _previewActive
                            ? 'Mini donuts, sweet corn, blue ribbons.'
                            : 'Tap to preview',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize:
                              (theme.textTheme.bodyMedium?.fontSize ?? 14) *
                              widget.value,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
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
                  Text(
                    'Pick your fair vibe',
                    style: theme.textTheme.titleMedium,
                  ),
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
    // The persona accents are tuned for light mode; lift toward white on
    // near-black dark surfaces so the icon/stripe stay legible.
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.40), p.color)
        : p.color;
    return FairCard(
      onTap: () => GoRouter.of(context).go('/persona'),
      categoryColor: accent,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(p.icon, color: accent, size: 26),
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
    // Link accents are tuned for light mode; lift toward white on near-black
    // dark surfaces so the icon stays legible.
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.40), color)
        : color;
    return FairCard(
      onTap: () async {
        await _open();
      },
      categoryColor: accent,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
          Icon(
            Symbols.arrow_outward_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
