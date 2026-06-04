import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../data/models/vendor.dart';
import '../directory/detail_screen.dart';
import '../directory/favorites.dart';
import 'category_filter.dart';

/// Detail sheet for a tapped [Vendor]. The "Find on map" CTA closes the
/// sheet and asks the map to fly to the vendor — handled by [onFindOnMap].
class VendorDetailSheet extends ConsumerWidget {
  const VendorDetailSheet({
    super.key,
    required this.vendor,
    required this.scrollController,
    this.onClose,
    this.onFindOnMap,
  });

  final Vendor vendor;
  final ScrollController scrollController;
  final VoidCallback? onClose;
  final VoidCallback? onFindOnMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cat = categoryFor(vendor.category);
    final menu = vendor.menu;

    // Favorites — vendor key matches the format used by SearchHit in the directory.
    final favKey = 'vendor:${vendor.id}';
    final isFav = ref.watch(favoritesProvider).contains(favKey);

    // Only show location text when it gives actionable information.
    // Exclude generic strings that tell the user nothing useful:
    //   "Multiple locations" → redirect to map
    //   "Near [building/vendor]" → too vague, map shows it better
    //   "Various locations" → same as multiple
    final locText = vendor.locationDescription;
    final locLower = locText.toLowerCase();
    final hasSpecificLocation = locText.isNotEmpty &&
        !locLower.startsWith('multiple') &&
        !locLower.startsWith('various') &&
        !locLower.startsWith('near ') &&
        locText.length > 8;

    return _SheetSurface(
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          // ── Header row ───────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CategoryDisc(category: cat, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            vendor.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (vendor.isNew) ...[
                          const SizedBox(width: 6),
                          _Pill(label: 'New', color: FairColors.cornYellowDark),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Pill(label: cat.label, color: cat.color),
                        if (vendor.subcategory.isNotEmpty)
                          _Pill(
                            label: _humanise(vendor.subcategory),
                            color: scheme.secondary,
                          ),
                        if (vendor.cashOnly)
                          _Pill(
                            label: 'Cash only',
                            color: FairColors.warning,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              // ── Favorite star ─────────────────────────────────────────
              Semantics(
                button: true,
                label: isFav ? 'Remove from favorites' : 'Save to favorites',
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () =>
                        ref.read(favoritesProvider.notifier).toggle(favKey),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        isFav
                            ? Symbols.star_rounded
                            : Symbols.star_outline_rounded,
                        color: isFav
                            ? FairColors.cornYellowDark
                            : scheme.onSurfaceVariant,
                        size: 26,
                      ),
                    ),
                  ),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Symbols.close_rounded),
                  onPressed: onClose,
                ),
            ],
          ),

          const SizedBox(height: 18),

          // ── Signature item ────────────────────────────────────────────
          // Banner color comes from cat.color — already category-semantic.
          if (vendor.signatureItem != null &&
              vendor.signatureItem!.isNotEmpty) ...[
            _SignatureBanner(text: vendor.signatureItem!, color: cat.color),
            const SizedBox(height: 16),
          ],

          // ── Location — only specific addresses, not "Multiple locations" ──
          if (hasSpecificLocation)
            _MetaRow(
              icon: Symbols.location_on_rounded,
              label: locText,
            )
          else if (!hasSpecificLocation && onFindOnMap != null)
            _MetaRow(
              icon: Symbols.location_on_rounded,
              label: 'Multiple stands — tap "Find on map" to see all locations',
              muted: true,
            ),

          const SizedBox(height: 20),

          // ── Action buttons ────────────────────────────────────────────
          if (onFindOnMap != null)
            FilledButton.icon(
              onPressed: onFindOnMap,
              icon: const Icon(Symbols.my_location_rounded),
              label: const Text('Find on map'),
              style: FilledButton.styleFrom(
                backgroundColor: cat.color,
                foregroundColor: cat.color.computeLuminance() < 0.5
                    ? Colors.white
                    : FairColors.ink,
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      _openDirections(vendor.location, vendor.name),
                  icon: const Icon(Symbols.directions_rounded),
                  label: const Text('Directions'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => DetailScreen(payload: vendor),
                    ),
                  ),
                  icon: const Icon(Symbols.open_in_new_rounded, size: 18),
                  label: const Text('Full details'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
            ],
          ),

          // ── Menu guide ────────────────────────────────────────────────
          if (menu.isNotEmpty) ...[
            const SizedBox(height: 24),
            _MenuExpander(items: menu, accent: cat.color),
          ],
        ],
      ),
    );
  }

  static String _humanise(String s) =>
      s.replaceAll('_', ' ').replaceAll('-', ' ');

  static Future<void> _openDirections(LatLng p, String label) async {
    final lat = p.latitude.toStringAsFixed(6);
    final lng = p.longitude.toStringAsFixed(6);
    final encoded = Uri.encodeComponent(label);
    final isApple = !kIsWeb && (Platform.isIOS || Platform.isMacOS);
    final url = isApple
        ? Uri.parse('https://maps.apple.com/?q=$encoded&ll=$lat,$lng')
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {/* ignore */}
  }

}

class _MenuExpander extends StatefulWidget {
  const _MenuExpander({required this.items, required this.accent});
  final List<MenuItem> items;
  final Color accent;
  @override
  State<_MenuExpander> createState() => _MenuExpanderState();
}

class _MenuExpanderState extends State<_MenuExpander> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = widget.items;
    final shown =
        _expanded ? items : items.take(items.length > 4 ? 3 : items.length).toList();
    final hidden = items.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Menu',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ...shown.map((m) => _MenuTile(item: m, accent: widget.accent)),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = true),
              icon: const Icon(Symbols.expand_more_rounded),
              label: Text('Show $hidden more'),
            ),
          ),
        if (_expanded && items.length > 4)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = false),
              icon: const Icon(Symbols.expand_less_rounded),
              label: const Text('Collapse'),
            ),
          ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item, required this.accent});
  final MenuItem item;
  final Color accent;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 36,
            margin: const EdgeInsets.only(right: 12, top: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: item.isSignature ? 1.0 : 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (item.isNew) ...[
                      const SizedBox(width: 6),
                      _Pill(
                        label: 'New',
                        color: FairColors.cornYellowDark,
                      ),
                    ],
                    if (item.priceCents != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        item.formattedPrice,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ],
                ),
                if (item.description != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      item.description!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SignatureBanner extends StatelessWidget {
  const _SignatureBanner({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.14),
            color.withValues(alpha: 0.06),
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Symbols.star_rounded, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Signature item',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  text,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          // Drag handle — warm harvestAmber tint for a friendlier pull-to-dismiss.
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: FairColors.harvestAmber.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _CategoryDisc extends StatelessWidget {
  const _CategoryDisc({required this.category, this.size = 40});
  final MapCategory category;
  final double size;
  @override
  Widget build(BuildContext context) {
    final onColor = category.color.computeLuminance() < 0.5
        ? Colors.white
        : FairColors.ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: category.color,
        boxShadow: [
          BoxShadow(
            color: category.color.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(category.icon, color: onColor, size: size * 0.55),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color.computeLuminance() < 0.45
                  ? color
                  : FairColors.ink,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.label, this.muted = false});
  final IconData icon;
  final String label;
  final bool muted;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = muted
        ? theme.colorScheme.onSurfaceVariant
        : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
