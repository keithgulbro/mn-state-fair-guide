import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../services/intent_engine.dart';
import '../../services/voice_service.dart';
import '../personas/persona.dart';
import '../personas/persona_notifier.dart';
import '../settings/preferences.dart' show appPreferencesProvider;
import 'conversation_notifier.dart';
import 'widgets/assistant_turn_card.dart';
import 'widgets/voice_button.dart';

/// The `/ask` screen — a conversational interface that lets a fairgoer
/// say (or type) a question and get an answer + actionable shortcuts.
///
/// Architecture:
///   - The big mic button drives [VoiceService]; partials show under it.
///   - Final transcripts (or text-field submits) flow through
///     [IntentEngine.resolve] and become a [ConversationTurn].
///   - For voice input we auto-speak the assistant's reply via TTS.
///   - For typed input we stay silent (the user is reading, not listening).
class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key});

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen> {
  final TextEditingController _textCtl = TextEditingController();
  final ScrollController _scrollCtl = ScrollController();
  String _lastPartial = '';
  bool _busy = false;

  /// Cached user location once we obtain it — we don't block the UI on the
  /// permission prompt; the user can still ask questions without location
  /// and we fall back to the fair center.
  LatLng? _userLocation;
  bool _triedLocation = false;

  @override
  void dispose() {
    _textCtl.dispose();
    _scrollCtl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Mic + text submission
  // ---------------------------------------------------------------------------

  Future<void> _onMicTap() async {
    final voice = ref.read(voiceServiceProvider);
    final state = ref.read(voiceStateProvider);
    if (state is VoiceListening) {
      await voice.stopListening();
      return;
    }
    setState(() => _lastPartial = '');
    // Fire-and-forget — we never want the mic button to feel laggy because
    // the geolocator is still negotiating. The engine falls back to
    // fairCenter if [_userLocation] is null.
    unawaited(_ensureLocation());
    try {
      await voice.startListening(
        onResult: (transcript, isFinal) {
          setState(() => _lastPartial = transcript);
          if (isFinal && transcript.trim().isNotEmpty) {
            _submit(transcript, InputMode.voice);
          }
        },
      );
    } on VoiceUnavailable catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_voiceFallbackMessage(e.reason)),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("I couldn't start listening — type instead and I'll help."),
      ));
    }
  }

  String _voiceFallbackMessage(String reason) {
    switch (reason) {
      case 'platform-unsupported':
        return 'Voice not available on this device — type your question.';
      case 'mic-permission-denied':
        return 'Mic permission denied — type instead, or enable mic in Settings.';
      default:
        return "I couldn't get to your microphone — type instead.";
    }
  }

  Future<void> _submitText() async {
    final v = _textCtl.text.trim();
    if (v.isEmpty) return;
    _textCtl.clear();
    unawaited(_ensureLocation());
    await _submit(v, InputMode.typed);
  }

  Future<void> _submit(String utterance, InputMode mode) async {
    if (_busy) return;
    setState(() => _busy = true);
    final voice = ref.read(voiceServiceProvider);
    String? toSpeak;
    try {
      final engine = await ref.read(intentEngineProvider.future);
      final result = engine.resolve(utterance, userLocation: _userLocation);
      ref.read(conversationProvider.notifier).addTurn(
            userUtterance: utterance,
            result: result,
            mode: mode,
          );
      _scrollToBottom();
      // Speak when the user spoke their input (don't read back at people who
      // typed), or when they've opted into always-auto-speak. Either way only
      // if TTS isn't muted.
      final alwaysSpeak = ref.read(appPreferencesProvider).alwaysAutoSpeak;
      if ((mode == InputMode.voice || alwaysSpeak) &&
          ref.read(ttsEnabledProvider)) {
        toSpeak = result.spokenAnswer;
      }
    } catch (e) {
      ref.read(conversationProvider.notifier).addTurn(
            userUtterance: utterance,
            result: IntentResult.unknown(utterance),
            mode: mode,
          );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Speak AFTER releasing the busy lock — otherwise send/submit stays
    // disabled for the entire TTS playback. Fire-and-forget; VoiceService
    // owns its own speaking/idle state.
    if (toSpeak != null) {
      unawaited(voice.speak(toSpeak));
    }
  }

  void _scrollToBottom() {
    // Defer to next frame so the new turn is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtl.hasClients) return;
      _scrollCtl.animateTo(
        _scrollCtl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Location bootstrap
  // ---------------------------------------------------------------------------

  Future<void> _ensureLocation() async {
    if (_triedLocation) return;
    _triedLocation = true;
    // Allow tests / future location-mocking to bypass the geolocator
    // plugin entirely. Override [userLocationProvider] in the test harness
    // to return null and we skip the platform call.
    final override = ref.read(userLocationProvider);
    if (override != null) {
      setState(() => _userLocation = override);
      return;
    }
    if (!ref.read(locationLookupEnabledProvider)) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 4),
        ),
      );
      if (!mounted) return;
      setState(() {
        _userLocation = LatLng(pos.latitude, pos.longitude);
      });
    } catch (_) {
      // Best-effort. The engine will fall back to fairCenter.
    }
  }

  // ---------------------------------------------------------------------------
  // Action handling
  // ---------------------------------------------------------------------------

  Future<void> _handleAction(AssistantAction a) async {
    switch (a.kind) {
      case 'show_on_map':
        final id = a.targetId;
        // Use go() to switch the Map shell branch in place. Pushing the /map
        // branch route onto the root navigator re-instantiates the whole
        // StatefulShellRoute, duplicating its per-branch navigator GlobalKeys
        // (a "keyReservation.contains(key)" crash) and detaching the nav bar.
        if (id != null) {
          context.go('/map?focus=$id');
        } else {
          context.go('/map');
        }
      case 'open_directions':
        final loc = a.location;
        if (loc != null) {
          await _openDirections(loc, a.title ?? 'Destination');
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not open directions — location not available'),
          ));
        }
      case 'open_url':
        final url = a.url;
        if (url != null) {
          await launchUrl(Uri.parse(url),
              mode: LaunchMode.externalApplication);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not open — link not available'),
          ));
        }
      case 'open_menu':
        // Hand off to the directory feature once it ships.
        context.go('/directory?vendor=${a.targetId ?? ''}');
      case 'search_instead':
        context.go('/directory');
    }
  }

  Future<void> _openDirections(LatLng dest, String name) async {
    Uri uri;
    final lat = dest.latitude;
    final lng = dest.longitude;
    bool isIos = false;
    try {
      isIos = !kIsWeb && Platform.isIOS;
    } catch (_) {}
    if (isIos) {
      uri = Uri.parse('maps://?daddr=$lat,$lng&dirflg=w');
    } else {
      final encoded = Uri.encodeComponent(name);
      uri = Uri.parse('geo:$lat,$lng?q=$lat,$lng($encoded)');
    }
    final ok = await canLaunchUrl(uri);
    if (ok) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      // Web fallback — Google Maps directions.
      await launchUrl(
        Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=walking'),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  Future<void> _readAgain(ConversationTurn turn) async {
    await ref.read(voiceServiceProvider).speak(turn.result.spokenAnswer);
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final turns = ref.watch(conversationProvider);
    final voiceState = ref.watch(voiceStateProvider);
    final ttsEnabled = ref.watch(ttsEnabledProvider);
    final persona = ref.watch(personaProvider);

    final mode = switch (voiceState) {
      VoiceListening() => VoiceButtonMode.listening,
      VoiceProcessing() => VoiceButtonMode.processing,
      VoiceIdle(unavailable: true) => VoiceButtonMode.disabled,
      _ => VoiceButtonMode.idle,
    };

    final unavailableReason = voiceState is VoiceIdle && voiceState.unavailable
        ? voiceState.reason
        : null;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              ttsEnabled: ttsEnabled,
              hasHistory: turns.isNotEmpty,
              onToggleTts: () => ref
                  .read(ttsEnabledProvider.notifier)
                  .update((s) => !s),
              onClear: () =>
                  ref.read(conversationProvider.notifier).clear(),
            ),
            Expanded(
              child: turns.isEmpty
                  ? _EmptyState(
                      partial: _lastPartial,
                      onSuggestionTap: (text) {
                        _textCtl.text = _textCtl.text.trim().isEmpty
                            ? text
                            : '${_textCtl.text} $text';
                        _submit(_textCtl.text, InputMode.typed);
                      },
                      voiceMode: mode,
                      onMicTap: _onMicTap,
                      unavailableReason: unavailableReason,
                      persona: persona,
                      ttsEnabled: ttsEnabled,
                    )
                  : ListView.separated(
                      controller: _scrollCtl,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      itemCount: turns.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 16),
                      itemBuilder: (context, i) => AssistantTurnCard(
                        turn: turns[i],
                        onAction: _handleAction,
                        onReadAgain: () => _readAgain(turns[i]),
                      ),
                    ),
            ),
            if (turns.isNotEmpty)
              _CompactMicBar(
                partial: _lastPartial,
                voiceMode: mode,
                onMicTap: _onMicTap,
              ),
            _InputBar(
              controller: _textCtl,
              busy: _busy,
              onSubmit: _submitText,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.ttsEnabled,
    required this.hasHistory,
    required this.onToggleTts,
    required this.onClear,
  });
  final bool ttsEnabled;
  final bool hasHistory;
  final VoidCallback onToggleTts;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: FairColors.barnRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Symbols.assistant_rounded,
              fill: 1,
              color: FairColors.barnRed,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fair Guide',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  ttsEnabled
                      ? 'Voice replies on'
                      : 'Voice replies muted',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip:
                ttsEnabled ? 'Mute voice replies' : 'Unmute voice replies',
            icon: Icon(
              ttsEnabled
                  ? Symbols.volume_up_rounded
                  : Symbols.volume_off_rounded,
            ),
            onPressed: onToggleTts,
          ),
          if (hasHistory)
            IconButton(
              tooltip: 'Clear conversation',
              icon: const Icon(Symbols.delete_sweep_rounded),
              onPressed: onClear,
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty-state hero
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.partial,
    required this.onSuggestionTap,
    required this.voiceMode,
    required this.onMicTap,
    required this.unavailableReason,
    required this.persona,
    required this.ttsEnabled,
  });

  final String partial;
  final void Function(String text) onSuggestionTap;
  final VoiceButtonMode voiceMode;
  final VoidCallback onMicTap;
  final String? unavailableReason;
  final Persona? persona;
  final bool ttsEnabled;

  /// Baseline suggestions shown to every user. These are intentionally
  /// kept in the same order so the `Closest cookies` / `Where's the
  /// cattle barn` test fixtures keep matching.
  static const _suggestions = [
    "Closest cookies",
    "Bathroom near me",
    "What's new this year",
    "Concerts tonight",
    "Where's the cattle barn",
    "Baby animals",
    "Accessible parking",
    "I lost my keys",
  ];

  /// Persona-tailored prompts to prepend to the chip wrap. Each persona
  /// gets a short, high-signal phrase that reflects how that group tends
  /// to use the assistant first. Empty list (or null persona) means we
  /// fall straight through to the baseline suggestions.
  static const Map<String, List<String>> _personaSuggestions = {
    'family': [
      "Where's the closest changing table?",
      'Nursing room',
      'Best ride for a 4-year-old',
    ],
    'accessibility': [
      "Where's the closest accessible restroom?",
      'Quiet room',
      'Accessible parking',
    ],
    'teen': [
      'Tilt-a-Whirl',
      'New foods 2026',
    ],
    'music': [
      "What concert is tonight?",
      'Bandshell',
    ],
    'foodie': [
      "What's new this year",
      'Closest cheese curds',
    ],
    'livestock': [
      'Cattle Barn',
      'Miracle of Birth Center',
    ],
    'explorer': [
      "Where do I start?",
      'Must-do foods',
    ],
  };

  List<String> _orderedSuggestions() {
    final personaList = persona == null
        ? const <String>[]
        : _personaSuggestions[persona!.id] ?? const <String>[];
    if (personaList.isEmpty) return _suggestions;
    // De-dupe while preserving order: persona prompts come first, then
    // the baseline ones (skipping any that exactly duplicate a persona
    // prompt — case-insensitive).
    final seen = <String>{};
    final out = <String>[];
    for (final s in [...personaList, ..._suggestions]) {
      final key = s.toLowerCase();
      if (seen.add(key)) out.add(s);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The accessibility persona may include Deaf/hard-of-hearing users, so we
    // avoid voice-centric phrasing for that group.
    final voiceNeutral = persona?.id == 'accessibility';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        children: [
          Text(
            'Ask the fair guide',
            style: theme.textTheme.displaySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            voiceNeutral
                ? "Ask about \"where's the closest cookies?\""
                : "Try saying \"where's the closest cookies?\"",
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (ttsEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
              child: Text(
                'Voice replies are ON by default. Tap the speaker icon in the '
                'top right to mute.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          VoiceButton(mode: voiceMode, onTap: onMicTap),
          const SizedBox(height: 16),
          if (voiceMode == VoiceButtonMode.listening)
            Text(
              partial.isEmpty ? 'Listening…' : partial,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: scheme.primary,
              ),
              textAlign: TextAlign.center,
            )
          else if (voiceMode == VoiceButtonMode.disabled &&
              unavailableReason != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                unavailableReason!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else
            Text(
              'Tap the mic, or type below.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 28),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              voiceNeutral ? 'Ask about…' : 'Try saying…',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _orderedSuggestions())
                Semantics(
                  button: true,
                  label: 'Ask: $s',
                  child: ActionChip(
                    label: Text(s),
                    onPressed: () => onSuggestionTap(s),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Compact mic bar (shown above the text input once a conversation begins)
// ---------------------------------------------------------------------------

class _CompactMicBar extends StatelessWidget {
  const _CompactMicBar({
    required this.partial,
    required this.voiceMode,
    required this.onMicTap,
  });
  final String partial;
  final VoiceButtonMode voiceMode;
  final VoidCallback onMicTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (voiceMode != VoiceButtonMode.listening) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        border: Border(
          top: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          const Icon(Symbols.graphic_eq_rounded,
              color: FairColors.barnRed),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              partial.isEmpty ? 'Listening…' : partial,
              style: theme.textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: onMicTap,
            child: const Text('Stop'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Text input
// ---------------------------------------------------------------------------

class _InputBar extends ConsumerWidget {
  const _InputBar({
    required this.controller,
    required this.busy,
    required this.onSubmit,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // On the disabled (busy) fill the button sits on surfaceContainerHigh, so
    // its icon needs onSurfaceVariant; on the active primary fill it needs
    // onPrimary (near-white in light mode, near-black in dark mode). A flat
    // Colors.white would vanish on the near-white dark-mode primary.
    final sendIconColor =
        busy ? scheme.onSurfaceVariant : scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSubmit(),
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                prefixIcon: const Icon(Symbols.mic_rounded),
                hintText: 'Ask anything about the fair…',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                fillColor: scheme.surfaceContainer,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: scheme.outlineVariant),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: scheme.outlineVariant),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: scheme.primary, width: 2),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: busy ? scheme.surfaceContainerHigh : scheme.primary,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: busy ? null : onSubmit,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Symbols.send_rounded,
                  color: sendIconColor,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Optional pre-supplied user location, used by tests and (in the future)
/// any screen that hands off coordinates to the assistant. When `null`,
/// the screen falls back to `Geolocator.getCurrentPosition`.
final userLocationProvider = StateProvider<LatLng?>((ref) => null);

/// When `false`, the screen skips the geolocator plugin entirely. Tests
/// override this to keep platform channels out of the picture.
final locationLookupEnabledProvider = StateProvider<bool>((ref) => true);

