import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/intent_engine.dart';

/// How the user input arrived. Determines whether we auto-speak the
/// assistant's reply (we only do so for `voice` input).
enum InputMode { voice, typed }

class ConversationTurn {
  ConversationTurn({
    required this.id,
    required this.userUtterance,
    required this.result,
    required this.mode,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final String id;
  final String userUtterance;
  final IntentResult result;
  final InputMode mode;
  final DateTime timestamp;
}

/// In-memory chat history. Deliberately not persisted — assistant chats
/// are ephemeral by design (they often contain location-specific or
/// time-specific answers that age out fast).
class ConversationNotifier extends StateNotifier<List<ConversationTurn>> {
  ConversationNotifier() : super(const []);

  int _seq = 0;

  void addTurn({
    required String userUtterance,
    required IntentResult result,
    required InputMode mode,
  }) {
    _seq += 1;
    final turn = ConversationTurn(
      id: 'turn-$_seq',
      userUtterance: userUtterance,
      result: result,
      mode: mode,
    );
    state = [...state, turn];
  }

  void clear() {
    state = const [];
  }
}

final conversationProvider =
    StateNotifierProvider<ConversationNotifier, List<ConversationTurn>>((ref) {
  return ConversationNotifier();
});

/// User-controlled toggle: should the assistant speak its replies aloud
/// when the input came from voice? Defaults to on.
final ttsEnabledProvider = StateProvider<bool>((ref) => true);
