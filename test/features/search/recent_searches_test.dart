import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/features/search/recent_searches.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tests for [RecentSearchesNotifier] / [recentSearchesProvider].
///
/// The notifier keeps at most 10 entries (`_maxItems`), most-recent-first,
/// deduped case-insensitively, persisted to the `directory.recent_searches`
/// SharedPreferences key as a newline-... actually a StringList.
void main() {
  const prefsKey = 'directory.recent_searches';

  /// Drains the microtask/event queue so the notifier's async `_hydrate`
  /// and `_persist` futures complete before we assert.
  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('hydration from SharedPreferences', () {
    test('hydrates state from existing prefs, most-recent-first', () async {
      SharedPreferences.setMockInitialValues({
        prefsKey: <String>['corndog', 'sweet martha', 'ferris wheel'],
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Force creation of the notifier (triggers _hydrate in the ctor).
      expect(container.read(recentSearchesProvider), isA<List<String>>());

      await settle();

      expect(
        container.read(recentSearchesProvider),
        equals(<String>['corndog', 'sweet martha', 'ferris wheel']),
      );
    });

    test('starts empty when there is nothing stored', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(recentSearchesProvider);
      await settle();

      expect(container.read(recentSearchesProvider), isEmpty);
    });

    test('hydration caps at 10 even if storage somehow holds more', () async {
      final stored =
          List<String>.generate(15, (i) => 'query-$i', growable: false);
      SharedPreferences.setMockInitialValues({prefsKey: stored});

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(recentSearchesProvider);
      await settle();

      final state = container.read(recentSearchesProvider);
      expect(state, hasLength(10));
      // Order preserved: first 10 of the stored list.
      expect(state, equals(stored.take(10).toList()));
    });
  });

  group('add', () {
    test('prepends a new query at the front', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await settle();

      await notifier.add('corndog');
      await notifier.add('lemonade');

      expect(
        container.read(recentSearchesProvider),
        equals(<String>['lemonade', 'corndog']),
      );
    });

    test('dedupes case-insensitively and moves the entry to the front',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await settle();

      await notifier.add('Corndog');
      await notifier.add('Lemonade');
      await notifier.add('Pronto Pups');
      // Re-add with different casing — should not duplicate, should move up.
      await notifier.add('cORNDOG');

      final state = container.read(recentSearchesProvider);
      expect(state, hasLength(3));
      // The freshly-added casing wins and sits at the front.
      expect(state.first, equals('cORNDOG'));
      // Only one "corndog" regardless of case.
      expect(
        state.where((s) => s.toLowerCase() == 'corndog'),
        hasLength(1),
      );
      expect(state, equals(<String>['cORNDOG', 'Pronto Pups', 'Lemonade']));
    });

    test('trims whitespace and ignores queries shorter than 2 chars',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await settle();

      await notifier.add('   '); // whitespace only -> ignored
      await notifier.add('a'); // length 1 -> ignored
      await notifier.add('  ai  '); // trims to "ai" (length 2) -> kept

      expect(
        container.read(recentSearchesProvider),
        equals(<String>['ai']),
      );
    });

    test('caps the list at 10 entries, dropping the oldest', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await settle();

      for (var i = 0; i < 12; i++) {
        await notifier.add('query-$i');
      }

      final state = container.read(recentSearchesProvider);
      expect(state, hasLength(10));
      // Most recent at front.
      expect(state.first, equals('query-11'));
      // Oldest two should have fallen off.
      expect(state.contains('query-0'), isFalse);
      expect(state.contains('query-1'), isFalse);
      expect(state.last, equals('query-2'));
    });

    test('persists added queries to SharedPreferences under the pref key',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(recentSearchesProvider.notifier);
      await settle();

      await notifier.add('mini donuts');
      await notifier.add('cheese curds');

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList(prefsKey),
        equals(<String>['cheese curds', 'mini donuts']),
      );
    });
  });
}
