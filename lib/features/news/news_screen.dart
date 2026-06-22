import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../services/news_service.dart';

/// "What's new with the Fair" — a chronological feed combining official
/// announcements with curated press coverage. Pull-to-refresh forces a
/// network round-trip and bypasses the cache.
class NewsScreen extends ConsumerWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final feed = ref.watch(newsFeedProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('What\'s happening'),
        backgroundColor: theme.colorScheme.surface,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Symbols.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: RefreshIndicator(
        color: theme.colorScheme.primary,
        onRefresh: () async {
          // Force a real network round-trip (bypassing + refreshing the cache),
          // then re-read the provider so the UI shows the fresh feed.
          await ref.read(newsServiceProvider).fetch(force: true);
          ref.invalidate(newsFeedProvider);
          await ref.read(newsFeedProvider.future);
        },
        child: feed.when(
          loading: () => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: const [
              SkeletonCard(),
              SizedBox(height: 12),
              SkeletonCard(),
              SizedBox(height: 12),
              SkeletonCard(),
            ],
          ),
          error: (e, _) => EmptyState(
            icon: Symbols.cloud_off_rounded,
            title: 'Couldn\'t load the news',
            message:
                'We couldn\'t pull the latest news. Try again?',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(newsFeedProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                children: const [
                  EmptyState(
                    icon: Symbols.newspaper_rounded,
                    title: 'Quiet on the midway',
                    message:
                        'No announcements yet — the Fair is still warming up. Give it a pull and we\'ll check for you.',
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _NewsCard(item: items[i]),
            );
          },
        ),
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.item});
  final NewsItem item;

  /// Tag accent, brightened for dark mode. The base light-mode hues
  /// (harvestAmber / lakeBlue) are too dim for small-text AA contrast on a
  /// near-black card, so in dark mode we use the higher-contrast variants
  /// already defined in FairColors' dark category ramp.
  Color _accentFor(bool isDark) {
    switch (item.tag) {
      case 'official':
        return isDark
            ? FairColors.categoryDark['kidway']! // warm ochre, AA on dark
            : FairColors.harvestAmber;
      case 'news':
      default:
        return isDark
            ? FairColors.categoryDark['drink']! // brighter slate blue
            : FairColors.lakeBlue;
    }
  }

  Future<void> _open(BuildContext context) async {
    final url = item.url;
    if (url == null) return;
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
      debugPrint('NewsCard: cannot launch URL: $url');
    } catch (e) {
      debugPrint('NewsCard: failed to open URL $url: $e');
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open link.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = _accentFor(theme.brightness == Brightness.dark);
    final formatter = DateFormat.MMMd();
    final card = FairCard(
      onTap: item.url == null ? null : () => _open(context),
      categoryColor: accent,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  item.tag == 'official'
                      ? Symbols.verified_rounded
                      : Symbols.newspaper_rounded,
                  size: 18,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    item.source,
                    style: theme.textTheme.labelMedium?.copyWith(color: accent),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                const Spacer(),
                Text(
                  formatter.format(item.publishedAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(item.title, style: theme.textTheme.titleMedium),
            if (item.summary.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                item.summary,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (item.url != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Read more',
                    style: theme.textTheme.labelLarge?.copyWith(color: accent),
                  ),
                  const SizedBox(width: 4),
                  Icon(Symbols.arrow_outward_rounded, size: 16, color: accent),
                ],
              ),
            ],
          ],
      ),
    );
    return Semantics(
      button: item.url != null,
      label: '${item.source}, ${item.title}. ${item.summary}',
      child: card,
    );
  }
}
