import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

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
///   1. **Riverpod-friendly.** Drives a [voiceStateProvider] so any widget
///      can show "listening" pulses without owning the plugins.
///   2. **Mockable.** Tests subclass [VoiceService] and override the four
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
  bool _ttsConfigured = false;
  Completer<void>? _speakCompleter;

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
          onError: (e) => _setState(VoiceError(message: e.errorMsg)),
          onStatus: (status) {
            if (status == 'notListening' || status == 'done') {
              _ifInState<VoiceListening>((_) => _setState(const VoiceIdle()));
            }
          },
        );
      } catch (e) {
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

    final granted = await _speech.hasPermission;
    if (!granted) {
      _setState(const VoiceIdle(
        unavailable: true,
        reason:
            "I need microphone permission to listen. Type your question instead, or enable mic in Settings.",
      ));
      throw const VoiceUnavailable('mic-permission-denied');
    }

    _setState(const VoiceListening(partialText: ''));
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
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      if (!_ttsConfigured) {
        _ttsConfigured = true;
        await _tts.setLanguage('en-US');
        await _tts.setSpeechRate(0.46);
        await _tts.setPitch(1.0);
        await _tts.awaitSpeakCompletion(true);
        _tts.setCompletionHandler(() {
          _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
          _speakCompleter?.complete();
        });
        _tts.setCancelHandler(() {
          _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
          _speakCompleter?.complete();
        });
        _tts.setErrorHandler((_) {
          _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
          _speakCompleter?.complete();
        });
      }
      _speakCompleter = Completer<void>();
      _setState(VoiceSpeaking(text: text));
      await _tts.speak(text);
      // `awaitSpeakCompletion(true)` makes `speak` return when finished,
      // but on some platforms the completion handler still does the work.
    } catch (_) {
      _setState(const VoiceIdle());
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {/* best-effort */}
    _ifInState<VoiceSpeaking>((_) => _setState(const VoiceIdle()));
  }

  // ---------------------------------------------------------------------------
  // Provider plumbing
  // ---------------------------------------------------------------------------

  void _setState(VoiceState s) {
    final r = ref;
    if (r == null) return;
    r.read(voiceStateProvider.notifier).set(s);
  }

  void _ifInState<T extends VoiceState>(void Function(T s) f) {
    final r = ref;
    if (r == null) return;
    final cur = r.read(voiceStateProvider);
    if (cur is T) f(cur);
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
  return VoiceService(ref: ref);
});
