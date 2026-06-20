import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Aggregates "what's new with the State Fair" stories from public RSS feeds
/// + the bundled `news_seed.json`.
///
/// We intentionally avoid scraping HTML pages — RSS is stable, ToS-friendly,
/// and easy to parse. If a feed is down or rate-limits us we fall back to
/// the seed data so the screen still has content.
///
/// The list of feeds is *small and curated*: every entry must be a Minnesota
/// outlet that regularly publishes State Fair coverage during the run-up.
class NewsService {
  NewsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _cacheKey = 'news_cache_v1';
  static const Duration _refreshAfter = Duration(hours: 2);

  /// Curated feeds. Each tuple is (source label, RSS url, default tag).
  static const List<(String, String, String)> _feeds = [
    (
      'MN State Fair',
      'https://www.mnstatefair.org/news/feed/',
      'official',
    ),
    (
      'MPR News',
      'https://www.mprnews.org/feed/topic/minnesota-state-fair',
      'news',
    ),
    (
      'Star Tribune',
      'https://www.startribune.com/local/?formatcontent=rss&tag=minnesota+state+fair',
      'news',
    ),
    (
      'Bring Me The News',
      'https://bringmethenews.com/.rss/full/?q=minnesota+state+fair',
      'news',
    ),
  ];

  /// Returns a sorted, deduplicated list of news items.
  /// Official announcements are pinned above general press coverage;
  /// within each tier items are ordered newest-first.
  /// Cache TTL is `_refreshAfter`; pass `force: true` for pull-to-refresh.
  Future<List<NewsItem>> fetch({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!force) {
      final cached = _readCache(prefs);
      if (cached != null) return cached;
    }

    final results = <NewsItem>[];
    for (final feed in _feeds) {
      try {
        final resp = await _client
            .get(Uri.parse(feed.$2))
            .timeout(const Duration(seconds: 6));
        if (resp.statusCode != 200) continue;
        results.addAll(_parseRss(resp.body, source: feed.$1, tag: feed.$3));
      } catch (_) {
        // Skip a failing feed — never let one bad feed sink the screen.
      }
    }

    // RSS feeds (especially "search-style" URLs) often return an outlet's
    // full feed if the search parameter is ignored. Filter for items that
    // actually mention the Fair — otherwise a Fair app shows random stories.
    final relevant = results.where(_isFairRelevant).toList();

    // Bundled seed (curated stories) — always merge in so the screen has
    // useful content even when networks are offline (the user is likely on
    // crowded fair Wi-Fi or weak LTE). Seed items pass the relevance gate
    // by definition, so skip the filter for them.
    relevant.addAll(await _loadSeed());

    final deduped = _dedupe(relevant);
    // Official MN State Fair announcements always appear before general press.
    // Within each tier the list is newest-first.
    deduped.sort((a, b) {
      final tagRank = _tagRank(a.tag).compareTo(_tagRank(b.tag));
      if (tagRank != 0) return tagRank;
      return b.publishedAt.compareTo(a.publishedAt);
    });

    await _writeCache(prefs, deduped);
    return deduped;
  }

  /// Priority rank for the tag field — lower value sorts first.
  static int _tagRank(String tag) => tag == 'official' ? 0 : 1;

  /// A news item is "Fair-relevant" if its title or summary mentions any of
  /// these keywords (case-insensitive). Official-source items bypass the
  /// filter — everything they publish is on-topic by definition.
  static const _fairKeywords = <String>{
    'state fair',
    'great minnesota',
    'fairgrounds',
    'grandstand',
    'skyride',
    'midway',
    'kidway',
    'dairy building',
    'cattle barn',
    'crop art',
    'princess kay',
    'sweet martha',
    'pronto pup',
    'cheese curd',
    'mini donut',
    'butter sculpture',
    'mn state fair',
    'fair food',
    '4-h building',
    'falcon heights',
    'snelling',
    'machinery hill',
  };

  static bool _isFairRelevant(NewsItem n) {
    if (n.source.toLowerCase().contains('state fair') || n.tag == 'official') {
      return true;
    }
    final haystack = '${n.title.toLowerCase()} ${n.summary.toLowerCase()}';
    return _fairKeywords.any(haystack.contains);
  }

  // ---- helpers ---------------------------------------------------------

  Future<List<NewsItem>> _loadSeed() async {
    try {
      final txt = await rootBundle.loadString('assets/data/news_seed.json');
      final raw = json.decode(txt);
      final list = raw is List
          ? raw
          : (raw is Map ? (raw['items'] as List? ?? const []) : const []);
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) NewsItem.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  List<NewsItem>? _readCache(SharedPreferences prefs) {
    final txt = prefs.getString(_cacheKey);
    if (txt == null) return null;
    try {
      final raw = json.decode(txt) as Map<String, dynamic>;
      final fetchedAt =
          DateTime.fromMillisecondsSinceEpoch(raw['fetched_at'] as int);
      if (DateTime.now().difference(fetchedAt) > _refreshAfter) return null;
      final items = (raw['items'] as List)
          .cast<Map<String, dynamic>>()
          .map(NewsItem.fromJson)
          .toList();
      return items;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(
      SharedPreferences prefs, List<NewsItem> items) async {
    final payload = json.encode({
      'fetched_at': DateTime.now().millisecondsSinceEpoch,
      'items': items.map((e) => e.toJson()).toList(),
    });
    await prefs.setString(_cacheKey, payload);
  }

  List<NewsItem> _dedupe(List<NewsItem> items) {
    final seen = <String>{};
    final out = <NewsItem>[];
    for (final n in items) {
      final key = n.url ?? n.title.toLowerCase();
      if (seen.add(key)) out.add(n);
    }
    return out;
  }

  /// Minimal regex-based RSS / Atom parser. We deliberately avoid pulling
  /// in a full XML library: feeds are well-formed enough for tag extraction
  /// and we already validate via the (`if statusCode == 200`) gate.
  static List<NewsItem> _parseRss(String body,
      {required String source, required String tag}) {
    final out = <NewsItem>[];
    final isAtom = body.contains('<feed') && body.contains('xmlns="http://www.w3.org/2005/Atom"');
    final itemPattern = isAtom
        ? RegExp(r'<entry[\s\S]*?</entry>', caseSensitive: false)
        : RegExp(r'<item[\s\S]*?</item>', caseSensitive: false);
    for (final m in itemPattern.allMatches(body)) {
      final chunk = m.group(0)!;
      final title = _extract(chunk, ['title']);
      final link = _extractLink(chunk, isAtom: isAtom);
      final summary = _extract(chunk,
          ['description', 'summary', 'content:encoded', 'content']);
      final pub = _extract(chunk, ['pubDate', 'published', 'updated']);
      if (title == null) continue;
      out.add(NewsItem(
        id: 'rss::${link ?? title}',
        title: _stripHtml(title),
        summary: summary == null ? '' : _stripHtml(summary).trim(),
        url: link,
        source: source,
        publishedAt: _parseDate(pub) ?? DateTime.now(),
        tag: tag,
      ));
    }
    return out;
  }

  static String? _extract(String chunk, List<String> tags) {
    for (final tag in tags) {
      final m = RegExp('<$tag[^>]*?>([\\s\\S]*?)</$tag>',
              caseSensitive: false)
          .firstMatch(chunk);
      if (m != null) {
        final raw = m.group(1)!.trim();
        // If the value is wrapped in CDATA, return the unwrapped contents.
        final cdata =
            RegExp(r'<!\[CDATA\[([\s\S]*?)\]\]>').firstMatch(raw);
        if (cdata != null) return cdata.group(1)!.trim();
        return raw;
      }
    }
    return null;
  }

  static String? _extractLink(String chunk, {required bool isAtom}) {
    if (isAtom) {
      final m = RegExp(r'<link\s+[^>]*href="([^"]+)"', caseSensitive: false)
          .firstMatch(chunk);
      return m?.group(1);
    }
    final m = RegExp(r'<link[^>]*>([\s\S]*?)</link>', caseSensitive: false)
        .firstMatch(chunk);
    return m?.group(1)?.trim();
  }

  static String _stripHtml(String s) {
    final noTags = s.replaceAll(RegExp(r'<[^>]*>'), '');
    return noTags
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    final candidates = [raw, raw.trim()];
    for (final c in candidates) {
      try {
        return DateTime.parse(c);
      } catch (_) {}
    }
    // RFC822-ish — pull just yyyy-MM-dd if present.
    final m = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (m != null) {
      return DateTime(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
    }
    return null;
  }
}

class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.source,
    required this.publishedAt,
    this.url,
    this.imageUrl,
    this.tag = 'news',
  });

  final String id;
  final String title;
  final String summary;
  final String source;
  final DateTime publishedAt;
  final String? url;
  final String? imageUrl;
  final String tag;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'source': source,
        'published_at': publishedAt.toIso8601String(),
        'url': url,
        'image_url': imageUrl,
        'tag': tag,
      };

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: (j['id'] as String?) ?? (j['url'] as String? ?? j['title'] as String),
        title: j['title'] as String,
        summary: (j['summary'] as String?) ?? '',
        source: (j['source'] as String?) ?? 'Minnesota State Fair',
        publishedAt: DateTime.tryParse(j['published_at']?.toString() ?? '') ??
            DateTime.now(),
        url: j['url'] as String?,
        imageUrl: j['image_url'] as String?,
        tag: (j['tag'] as String?) ?? 'news',
      );
}

final newsServiceProvider = Provider<NewsService>((ref) => NewsService());

/// Reads the cached feed (or fetches once on a cold cache). Pull-to-refresh
/// forces a network round-trip by calling `newsServiceProvider.fetch(force:
/// true)` (which write-throughs the cache) and then invalidating this provider
/// — see NewsScreen's onRefresh. A sticky "force" flag is deliberately avoided:
/// it would make every subsequent load skip the cache for the whole session.
final newsFeedProvider = FutureProvider<List<NewsItem>>((ref) async {
  return ref.watch(newsServiceProvider).fetch();
});
