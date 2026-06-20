import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/features/map/category_filter.dart';

/// The complete set of category keys defined in [kMapCategories].
Set<String> _allKeys() => {for (final c in kMapCategories) c.key};

void main() {
  group('CategoryFilter / categoryFilterProvider', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('initial state contains every kMapCategories key', () {
      final state = container.read(categoryFilterProvider);
      expect(state, equals(_allKeys()));
      // Sanity: every known key is present individually.
      for (final c in kMapCategories) {
        expect(state.contains(c.key), isTrue, reason: 'missing ${c.key}');
      }
      // No phantom keys.
      expect(state.length, kMapCategories.length);
    });

    test('toggle(key) removes a present key then re-adds it', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      const key = 'food';

      expect(container.read(categoryFilterProvider).contains(key), isTrue);

      // First toggle: removed.
      notifier.toggle(key);
      expect(container.read(categoryFilterProvider).contains(key), isFalse);
      expect(
        container.read(categoryFilterProvider).length,
        kMapCategories.length - 1,
      );

      // Second toggle: re-added.
      notifier.toggle(key);
      expect(container.read(categoryFilterProvider).contains(key), isTrue);
      expect(container.read(categoryFilterProvider), equals(_allKeys()));
    });

    test('toggle only affects the targeted key', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      notifier.toggle('parking');

      final state = container.read(categoryFilterProvider);
      expect(state.contains('parking'), isFalse);
      // All other keys remain.
      for (final c in kMapCategories) {
        if (c.key == 'parking') continue;
        expect(state.contains(c.key), isTrue, reason: 'lost ${c.key}');
      }
    });

    test('toggle creates a new Set instance (immutable update)', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      final before = container.read(categoryFilterProvider);
      notifier.toggle('food');
      final after = container.read(categoryFilterProvider);
      expect(identical(before, after), isFalse);
    });

    test('clear empties the visible set', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      notifier.clear();
      expect(container.read(categoryFilterProvider), isEmpty);
    });

    test('showAll restores every category after a clear', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      notifier.clear();
      expect(container.read(categoryFilterProvider), isEmpty);

      notifier.showAll();
      expect(container.read(categoryFilterProvider), equals(_allKeys()));
    });

    test('setAll replaces state with a custom set of keys', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      notifier.setAll(const ['food', 'drink', 'ride']);

      final state = container.read(categoryFilterProvider);
      expect(state, equals({'food', 'drink', 'ride'}));
      expect(state.length, 3);
    });

    test('setAll copies the input — later state changes do not mutate it', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      final source = <String>['food', 'drink'];
      notifier.setAll(source);
      source.add('ride');

      expect(container.read(categoryFilterProvider), equals({'food', 'drink'}));
    });

    test('toggle adds a key that is not currently present', () {
      final notifier = container.read(categoryFilterProvider.notifier);
      notifier.setAll(const ['food']);
      expect(container.read(categoryFilterProvider).contains('drink'), isFalse);

      notifier.toggle('drink');
      expect(container.read(categoryFilterProvider), equals({'food', 'drink'}));
    });

    test('a fresh container starts from the default all-visible state', () {
      // Mutate the first container.
      container.read(categoryFilterProvider.notifier).clear();
      expect(container.read(categoryFilterProvider), isEmpty);

      // A brand-new container is unaffected.
      final fresh = ProviderContainer();
      addTearDown(fresh.dispose);
      expect(fresh.read(categoryFilterProvider), equals(_allKeys()));
    });
  });
}
