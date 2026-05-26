import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/features/ai_assistant/ask_screen.dart';
import 'package:mn_state_fair/features/ai_assistant/conversation_notifier.dart';
import 'package:mn_state_fair/services/voice_service.dart';

/// Test fake: never actually touches the platform. Records what was spoken
/// and supplies its own transcripts on demand via [emit].
class _FakeVoiceService extends VoiceService {
  _FakeVoiceService({required Ref ref})
      : super(ref: ref, platformSupported: true);

  final List<String> spoken = [];
  VoiceResultCallback? _onResult;

  void emit(String text, {bool isFinal = false}) {
    _onResult?.call(text, isFinal);
  }

  @override
  Future<void> startListening({required VoiceResultCallback onResult}) async {
    _onResult = onResult;
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> speak(String text, {bool cancelPrevious = true}) async {
    spoken.add(text);
  }
}

FairData _smallFixture() {
  return FairData(
    info: FairInfo.fallback(),
    buildings: [
      Building(
        id: 'cattle-barn',
        name: 'Cattle Barn',
        category: 'livestock',
        description: 'Big cattle barn.',
        location: const LatLng(44.9792, -93.1727),
      ),
    ],
    vendors: const [],
    events: const [],
    newFoods: const [],
  );
}

GoRouter _testRouter() {
  return GoRouter(
    initialLocation: '/ask',
    routes: [
      GoRoute(path: '/ask', builder: (_, _) => const AskScreen()),
      GoRoute(
        path: '/map',
        builder: (_, _) =>
            const Scaffold(body: Text('Map stub')),
      ),
      GoRoute(
        path: '/directory',
        builder: (_, _) =>
            const Scaffold(body: Text('Directory stub')),
      ),
    ],
  );
}

Widget _harness({required ProviderContainer container}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(routerConfig: _testRouter()),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('empty state shows the headline + suggestions',
      (tester) async {
    late _FakeVoiceService fake;
    final container = ProviderContainer(overrides: [
      fairDataProvider.overrideWith((ref) async => _smallFixture()),
      locationLookupEnabledProvider.overrideWith((ref) => false),
      voiceServiceProvider.overrideWith((ref) {
        fake = _FakeVoiceService(ref: ref);
        return fake;
      }),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(_harness(container: container));
    await tester.pumpAndSettle();

    expect(find.text('Ask the fair guide'), findsOneWidget);
    expect(find.text('Closest cookies'), findsOneWidget);
    expect(find.text("Where's the cattle barn"), findsOneWidget);
  });

  testWidgets('typing a question adds a turn and renders the answer',
      (tester) async {
    final container = ProviderContainer(overrides: [
      fairDataProvider.overrideWith((ref) async => _smallFixture()),
      locationLookupEnabledProvider.overrideWith((ref) => false),
      voiceServiceProvider.overrideWith(
        (ref) => _FakeVoiceService(ref: ref),
      ),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(_harness(container: container));
    await tester.pumpAndSettle();

    // Type a building lookup and submit.
    await tester.enterText(
      find.byType(TextField),
      "where's the cattle barn",
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    // The user's bubble + the assistant's response should both be on
    // screen.
    expect(find.text("where's the cattle barn"), findsOneWidget);
    expect(find.textContaining('Cattle Barn'), findsWidgets);
    expect(find.text('Show on map'), findsOneWidget);
  });

  testWidgets('voice flow: emitting a final transcript triggers TTS',
      (tester) async {
    late _FakeVoiceService fake;
    final container = ProviderContainer(overrides: [
      fairDataProvider.overrideWith((ref) async => _smallFixture()),
      locationLookupEnabledProvider.overrideWith((ref) => false),
      voiceServiceProvider.overrideWith((ref) {
        fake = _FakeVoiceService(ref: ref);
        return fake;
      }),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(_harness(container: container));
    await tester.pumpAndSettle();

    // Tap the mic button to start listening.
    await tester.tap(find.bySemanticsLabel(
      'Ask the fair guide using your voice',
    ));
    await tester.pumpAndSettle();

    // Simulate a final transcript landing.
    fake.emit("where's the cattle barn", isFinal: true);
    await tester.pumpAndSettle();

    expect(find.textContaining('Cattle Barn'), findsWidgets);
    // Voice replies are on by default; the fake should have been asked
    // to speak the spoken answer.
    expect(fake.spoken, isNotEmpty);
  });

  testWidgets('empty utterance does not create a turn', (tester) async {
    final container = ProviderContainer(overrides: [
      fairDataProvider.overrideWith((ref) async => _smallFixture()),
      locationLookupEnabledProvider.overrideWith((ref) => false),
      voiceServiceProvider.overrideWith(
        (ref) => _FakeVoiceService(ref: ref),
      ),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(_harness(container: container));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    expect(container.read(conversationProvider), isEmpty);
  });
}
