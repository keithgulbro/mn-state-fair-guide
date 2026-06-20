import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

// ---------------------------------------------------------------------------
// Platform permissions — recap so future contributors don't have to dig.
// ---------------------------------------------------------------------------
// iOS (already declared in ios/Runner/Info.plist):
//   * `NSMicrophoneUsageDescription`        — required by AVAudioSession.
//   * `NSSpeechRecognitionUsageDescription` — required by the on-device /
//     cloud `SFSpeechRecognizer`. `speech_to_text` will silently fail to
//     initialise if this key is missing — *not* throw — which is why
//     `initialize()` returning `false` is treated as "platform unsupported"
//     rather than a hard error below.
// Android (already declared in android/app/src/main/AndroidManifest.xml):
//   * `android.permission.RECORD_AUDIO` — runtime permission, requested by
//     the plugin inside `hasPermission` so we don't need permission_handler
//     in the dependency graph.
//   * Speech recognition itself rides on Google's RecognitionService; on
//     devices without it the plugin reports `notListening` immediately and
//     `initialize()` returns false. Again: handled as "unsupported".
// We deliberately do not add any new permission declarations — the two
// plugins above already cover what we need.
// ---------------------------------------------------------------------------

/// Coarse-grained UI states the assistant screen subscribes to.
///
/// Why a sealed union instead of one big notifier-with-fields? Keeps the
/// UI's match statements exhaustive — adding a new state forces an
/// intentional update in the widget.
sealed class VoiceState {
  const VoiceState();
}

class VoiceIdle extends VoiceState {
  const VoiceIdle({this.unavailable = false, this.reason});

  /// `true` when the platform doesn't support speech recognition at all
  /// (e.g. desktop, headless tests, web) — the UI uses this to switch the
  /// mic button off and emphasize the typed input instead.
  final bool unavailable;
  final String? reason;
}

class VoiceListening extends VoiceState {
  const VoiceListening({this.partialText = ''});

  /// The most recent partial transcript while the user is speaking.
  final String partialText;
}

class VoiceProcessing extends VoiceState {
  const VoiceProcessing({required this.transcript});
  final String transcript;
}

class VoiceSpeaking extends VoiceState {
  const VoiceSpeaking({required this.text});
  final String text;
}

class VoiceError extends VoiceState {
  const VoiceError({required this.message});
  final String message;
}

/// Thrown synchronously by [VoiceService.startListening] when the host
/// platform can't run speech recognition (desktop, web, tests). The UI
/// catches this to fall back to typed input instead of swallowing the
/// failure into an unobservable Future.
class VoiceUnavailable implements Exception {
  const VoiceUnavailable(this.reason);
  final String reason;
  @override
  String toString() => 'VoiceUnavailable($reason)';
}

typedef VoiceResultCallback = void Function(String transcript, bool isFinal);

/// A thin, mockable wrapper around `speech_to_text` and `flutter_tts`.
///
/// Why a wrapper at all? Three reasons:
///   1. **Riverpod-friendly.** Drives a [voiceStateProvider] *and* a
///      broadcast [states] stream so any widget (or non-Riverpod consumer
///      such as the core `AccessibleVoiceButton`) can show "listening"
///      pulses without owning the plugins.
///   2. **Mockable.** Tests subclass [VoiceService] and override the
///      public methods — no platform channels needed.
///   3. **Future-proof.** When we eventually swap to a streaming LLM voice
///      backend, the call sites don't change.
class VoiceService {
  VoiceService({
    SpeechToText? speech,
    FlutterTts? tts,
    bool? platformSupported,
    this.ref,
  })  : _speech = speech ?? SpeechToText(),
        _tts = tts ?? FlutterTts(),
        _platformSupported = platformSupported ?? _defaultPlatformSupported();

  final SpeechToText _speech;
  final FlutterTts _tts;
  final bool _platformSupported;

  /// Riverpod handle used to push state into [voiceStateProvider]. Stored as
  /// a public field so subclasses (test fakes, future remote-backend swap)
  /// can replace behavior without losing the state-publishing path.
  final Ref? ref;

  bool _sttInitTried = false;
  bool _sttInitOk = false;
  bool _ttsInitTried = false;
  bool _ttsInitOk = false;
  bool _disposed = false;
  Completer<void>? _speakCompleter;
  VoiceState _lastState = const VoiceIdle();

  /// Broadcast stream of state changes. Mirrors [voiceStateProvider] but is
  /// safe to consume from places that don't have a Riverpod handle (e.g.
  /// `AccessibleVoiceButton`, which lives in `lib/core/` and stays Riverpod-
  /// free so it can be reused outside the Ask screen).
  final StreamController<VoiceState> _stateController =
      StreamController<VoiceState>.broadcast();

  /// Public read-only stream of [VoiceState] transitions.
  Stream<VoiceState> get states => _stateController.stream;

  /// The most recent state pushed through [states]. Useful for late
  /// subscribers (e.g. a widget mounted after the user already started
  /// speaking) so they don't have to wait for the next transition.
  VoiceState get currentState => _lastState;

  /// Whether this host can plausibly run speech recognition — exposed so
  /// the UI can render an honest disabled state instead of pretending.
  bool get platformSupported => _platformSupported;

  /// Returns `true` when the platform plausibly supports microphone-driven
  /// speech recognition. We refuse to even try on desktop/web because the
  /// `speech_to_text` plugin's behavior there is inconsistent.
  static bool _defaultPlatformSupported() {
    if (kIsWeb) return false;
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Begins capturing speech. Throws [VoiceUnavailable] synchronously if the
  /// host can't honor the request — desktop, web, or a denied mic permission.
  ///
  /// [onResult] is invoked once per partial transcript; the last call has
  /// `isFinal == true`. The service updates [voiceStateProvider] alongside.
  Future<void> startListening({required VoiceResultCallback onResult}) async {
    if (!_platformSupported) {
      _setState(const VoiceIdle(
        unavailable: true,
        reason: 'Voice input not available on this device — type instead.',
      ));
      throw const VoiceUnavailable('platform-unsupported');
    }

    if (!_sttInitTried) {
      _sttInitTried = true;
      try {
        _sttInitOk = await _speech.initialize(
          // Translate raw plugin error payloads into our friendly
          // [VoiceError] state. Anything that comes back here is recoverable
          // from the UI's perspective: we drop back to idle on the next tap.
          onError: (e) =>
              _setState(VoiceError(message: _friendlySttError(e.errorMsg))),
          onStatus: (status) {
            if (status == 'notListening' || status == 'done') {
              _ifInState<VoiceListening>((_) => _setState(const VoiceIdle()));
            }
          },
        );
      } catch (_) {
        // `initialize` can throw on partially-installed engines (e.g. an
        // emulator without Google's speech service). Swallow + treat as
        // "unsupported" so the UI doesn't have to learn plugin internals.
        _sttInitOk = false;
      }
    }

    if (!_sttInitOk) {
      _setState(const VoiceIdle(
        unavailable: true,
        reason:
            "I couldn't get to your microphone — type your question and I'll do my best.",
      ));
      throw const VoiceUnavailable('initialize-failed');
    }

    bool granted;
    try {
      granted = await _speech.hasPermission;
    } catch (_) {
      granted = false;
    }
    if (!granted) {
      _setState(const VoiceIdle(
        unavailable: true,
        reason:
            "I need microphone permission to listen. Type your question instead, or enable mic in Settings.",
      ));
      throw const VoiceUnavailable('mic-permission-denied');
    }

    _setState(const VoiceListening(partialText: ''));
    try {
      await _speech.listen(
        // Tuned for one-shot questions, not long-running dictation. Pause is
        // generous because fairgoers often hesitate mid-question.
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 10),
          pauseFor: const Duration(seconds: 2),
          localeId: 'en_US',
        ),
        onResult: (SpeechRecognitionResult r) {
          final text = r.recognizedWords;
          final isFinal = r.finalResult;
          _setState(VoiceListening(partialText: text));
          onResult(text, isFinal);
          if (isFinal) {
            _setState(VoiceProcessing(transcript: text));
          }
        },
      );
    } catch (e) {
      // `listen` can throw on Android if the recognition service isn't
      // ready (e.g. just-installed Google app). Surface as an error state
      // and let the caller decide whether to show a snackbar.
      _setState(VoiceError(message: _friendlySttError(e.toString())));
      rethrow;
    }
  }

  Future<void> stopListening() async {
    if (!_platformSupported) return;
    try {
      await _speech.stop();
    } catch (_) {
      // best-effort
    }
    _ifInState<VoiceListening>((_) => _setState(const VoiceIdle()));
  }

  /// Speaks [text] out loud. Slightly slower than default and at neutral
  /// pitch — fair guests range from kids to grandparents, so we err on the
  /// side of "easy to understand" over "snappy".
  ///
  /// [cancelPrevious] (default `true`) stops any in-flight utterance before
  /// starting this one — protects against the user mashing the mic and
  /// queueing up a wall of speech. Pass `false` only when you genuinely
  /// want sequential utterances (e.g. queuing a follow-up tip).
  ///
  /// If TTS can't initialise on this device (no engine installed), this
  /// silently no-ops rather than throwing — voice is an enhancement, not a
  /// requirement, and an exception here would block the textual reply.
  Future<void> speak(String text, {bool cancelPrevious = true}) async {
    if (text.trim().isEmpty) return;

    final ok = await _ensureTtsInit();
    if (!ok) {
      // No TTS engine — drop back to idle so the UI doesn't get stuck on a
      // "speaking" indicator that will never resolve.
      _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
      return;
    }

    if (cancelPrevious) {
      try {
        await _tts.stop();
      } catch (_) {
        // best-effort — `stop` on an already-stopped engine is a no-op on
        // some platforms and a benign error on others.
      }
      // Release any prior waiter so the previous `speak` future completes
      // instead of hanging when its handler is preempted.
      if (_speakCompleter?.isCompleted == false) {
        _speakCompleter!.complete();
      }
    }

    try {
      _speakCompleter = Completer<void>();
      _setState(VoiceSpeaking(text: text));
      await _tts.speak(text);
      // `awaitSpeakCompletion(true)` makes `speak` return when finished,
      // but on some platforms the completion handler still does the work.
    } catch (_) {
      _setState(const VoiceIdle());
    }
  }

  /// Lazy TTS bootstrap. Returns `false` if the device has no engine — at
  /// which point [speak] silently no-ops for the rest of the session.
  Future<bool> _ensureTtsInit() async {
    if (_ttsInitTried) return _ttsInitOk;
    _ttsInitTried = true;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setCompletionHandler(() {
        _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
        if (_speakCompleter?.isCompleted == false) {
          _speakCompleter!.complete();
        }
      });
      _tts.setCancelHandler(() {
        _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
        if (_speakCompleter?.isCompleted == false) {
          _speakCompleter!.complete();
        }
      });
      _tts.setErrorHandler((_) {
        _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
        if (_speakCompleter?.isCompleted == false) {
          _speakCompleter!.complete();
        }
      });
      _ttsInitOk = true;
    } catch (_) {
      // No engine available (mostly emulators / older Android images). Voice
      // replies become a no-op; the textual answer still renders.
      _ttsInitOk = false;
    }
    return _ttsInitOk;
  }

  /// Map raw plugin error strings to something a fairgoer can act on.
  /// The plugin emits codes like `error_speech_timeout`, `error_no_match`,
  /// `error_network`, `error_audio` — we collapse the common ones.
  String _friendlySttError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('permission')) {
      return "I need microphone permission to listen.";
    }
    if (lower.contains('network')) {
      return "I couldn't reach the speech service — check your connection.";
    }
    if (lower.contains('no_match') || lower.contains('no match')) {
      return "I didn't catch that — tap the mic and try again.";
    }
    if (lower.contains('timeout')) {
      return "I didn't hear anything — tap the mic and try again.";
    }
    if (lower.contains('busy')) {
      return "The microphone is busy — give it a second and try again.";
    }
    return "I couldn't listen just now — type your question instead.";
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {/* best-effort */}
    _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
  }

  /// Release the broadcast stream and stop the speech plugins. Riverpod calls
  /// this automatically when [voiceServiceProvider] is disposed. Without
  /// stopping the plugins the mic/TTS can keep running after the Ask screen is
  /// gone; each stop is isolated so one plugin throwing can't block the others.
  Future<void> dispose() async {
    _disposed = true;
    try {
      await _speech.stop();
    } catch (_) {/* best-effort */}
    try {
      await _tts.stop();
    } catch (_) {/* best-effort */}
    if (!_stateController.isClosed) {
      await _stateController.close();
    }
  }

  // ---------------------------------------------------------------------------
  // Provider plumbing
  // ---------------------------------------------------------------------------

  void _setState(VoiceState s) {
    _lastState = s;
    // A plugin completion/error handler can fire after the provider (and its
    // Ref) is disposed; reading a disposed Ref throws. Bail out early.
    if (_disposed) return;
    if (!_stateController.isClosed) {
      _stateController.add(s);
    }
    final r = ref;
    if (r == null) return;
    r.read(voiceStateProvider.notifier).set(s);
  }

  void _ifInState<T extends VoiceState>(void Function(T s) f) {
    final cur = _stateFromAnySource();
    if (cur is T) f(cur);
  }

  /// Prefer Riverpod's view of the world when available (it's the source of
  /// truth the UI binds to), and fall back to our local cache for tests that
  /// instantiate the service without a [Ref].
  VoiceState _stateFromAnySource() {
    final r = ref;
    if (r != null) return r.read(voiceStateProvider);
    return _lastState;
  }
}

class VoiceStateNotifier extends StateNotifier<VoiceState> {
  VoiceStateNotifier() : super(const VoiceIdle());
  void set(VoiceState s) => state = s;
}

final voiceStateProvider =
    StateNotifierProvider<VoiceStateNotifier, VoiceState>((ref) {
  return VoiceStateNotifier();
});

/// The singleton voice service, wired with the ref so it can publish state
/// changes. Override this in tests with `voiceServiceProvider.overrideWith`.
final voiceServiceProvider = Provider<VoiceService>((ref) {
  final service = VoiceService(ref: ref);
  ref.onDispose(service.dispose);
  return service;
});
