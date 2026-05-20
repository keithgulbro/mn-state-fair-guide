import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/services/news_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('seed fallback returns at least the bundled stories', () async {
    final svc = NewsService();
    // Network is unavailable in tests — every RSS feed errors out and
    // we should still get the bundled seed items.
    final items = await svc.fetch();
    expect(items, isNotEmpty,
        reason: 'seed file should always provide a floor of stories');
    final hasOfficial =
        items.any((i) => i.source.toLowerCase().contains('state fair'));
    expect(hasOfficial, isTrue,
        reason: 'curated seed includes official Fair announcements');
  });

  test('sort is newest-first', () async {
    final items = await NewsService().fetch();
    for (var i = 0; i + 1 < items.length; i++) {
      expect(
        items[i].publishedAt.isAfter(items[i + 1].publishedAt) ||
            items[i].publishedAt.isAtSameMomentAs(items[i + 1].publishedAt),
        isTrue,
        reason: 'news must be sorted newest-first',
      );
    }
  });

  test('NewsItem roundtrip JSON', () {
    final n = NewsItem(
      id: 'a',
      title: 'Hello',
      summary: 'World',
      source: 'Test',
      publishedAt: DateTime(2026, 5, 20, 12, 0),
      url: 'https://example.com',
      tag: 'official',
    );
    final back = NewsItem.fromJson(n.toJson());
    expect(back.id, n.id);
    expect(back.title, n.title);
    expect(back.summary, n.summary);
    expect(back.source, n.source);
    expect(back.publishedAt, n.publishedAt);
    expect(back.url, n.url);
    expect(back.tag, n.tag);
  });
}
