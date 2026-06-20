import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/fair_colors.dart';
import 'category_filter.dart';

/// Floating map legend ("key") — collapsed: a small "Key" pill button
/// bottom-left of the map. Expanded: a scrollable card listing the
/// currently-visible categories with a color swatch + icon + label so the
/// user can decode pin colors at a glance.
class MapLegend extends StatefulWidget {
  const MapLegend({super.key, required this.visibleKeys});
  final Set<String> visibleKeys;

  @override
  State<MapLegend> createState() => _MapLegendState();
}

class _MapLegendState extends State<MapLegend>
    with SingleTickerProviderStateMixin {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Categories in the visible set, in our canonical display order.
    final visible = [
      for (final c in kMapCategories)
        if (widget.visibleKeys.contains(c.key)) c,
    ];

    if (_open) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(
          maxWidth: 220,
          maxHeight: MediaQuery.of(context).size.height * 0.46,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: FairColors.slate900.withValues(alpha: 0.10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header — title + collapse button
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
              child: Row(
                children: [
                  const Icon(
                    Symbols.list_alt_rounded,
                    size: 16,
                    color: FairColors.slate700,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Map key',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: FairColors.slate900,
                    ),
                  ),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'Close map legend',
                    child: InkResponse(
                      radius: 18,
                      onTap: () => setState(() => _open = false),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Symbols.close_rounded,
                          size: 16,
                          color: FairColors.slate600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: visible.length,
                itemBuilder: (context, i) {
                  final c = visible[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    child: Row(
                      children: [
                        // Color disc + icon (mini version of the pin)
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: c.color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: FairColors.slate900.withValues(
                                  alpha: 0.18,
                                ),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Icon(c.icon, color: Colors.white, size: 13),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: FairColors.slate900,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    // Collapsed: pill button with key icon + small swatch row.
    return Semantics(
      button: true,
      label: 'Show map legend',
      child: Material(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(999),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _open = true),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: FairColors.slate900.withValues(alpha: 0.10),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Symbols.list_alt_rounded,
                  size: 16,
                  color: FairColors.slate700,
                ),
                const SizedBox(width: 6),
                Text(
                  'Key',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: FairColors.slate900,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (visible.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _SwatchRow(categories: visible.take(5).toList()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A few overlapping color discs showing a glanceable preview of what's
/// currently visible on the map.
class _SwatchRow extends StatelessWidget {
  const _SwatchRow({required this.categories});
  final List<MapCategory> categories;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 14.0 + categories.length * 10.0,
      height: 16,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < categories.length; i++)
            Positioned(
              left: i * 10.0,
              top: 0,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: categories[i].color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
