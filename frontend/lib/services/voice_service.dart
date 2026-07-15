// Wraps the on-device STT/TTS plugins behind a simple interface (Section 4).
// STT runs on-device (works offline, lower latency for wake detection).
// TTS defaults to a deep, calm male voice and paced, natural speech.
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

class VoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _speechInitialized = false;

  Future<bool> requestMicPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  Future<bool> initSpeech() async {
    if (_speechInitialized) return true;
    _speechInitialized = await _speech.initialize(
      onError: (e) => print('STT error: $e'),
      onStatus: (s) => print('STT status: $s'),
    );
    return _speechInitialized;
  }

  /// Starts listening and calls [onResult] with the live/final transcript.
  /// Stops automatically after a natural pause in speech.
  Future<void> startListening({
    required void Function(String text, bool isFinal) onResult,
    String localeId = 'en_US',
  }) async {
    await _speech.listen(
      onResult: (result) => onResult(result.recognizedWords, result.finalResult),
      localeId: localeId,
      listenMode: stt.ListenMode.confirmation,
      pauseFor: const Duration(seconds: 2),
    );
  }

  Future<void> stopListening() async => _speech.stop();

  bool get isListening => _speech.isListening;

  /// Configures the "deep, calm, natural male AI voice" described in Section 12.
  Future<void> configureVoice({String languageCode = 'en-US'}) async {
    await _tts.setLanguage(languageCode);
    await _tts.setPitch(0.85);       // slightly lower pitch -> deeper voice
    await _tts.setSpeechRate(0.46);   // slower, more natural pacing than default
    await _tts.setVolume(1.0);

    // Prefer a male voice if the platform exposes one.
    final voices = await _tts.getVoices;
    if (voices is List) {
      final maleVoice = voices.cast<Map>().firstWhere(
            (v) => (v['name'] ?? '').toString().toLowerCase().contains('male'),
            orElse: () => {},
          );
      if (maleVoice.isNotEmpty) {
        await _tts.setVoice({'name': maleVoice['name'], 'locale': maleVoice['locale']});
      }
    }
  }

  /// Speaks [text], calling [onAmplitude] with a rough 0.0–1.0 "loudness"
  /// estimate on each progress tick, so the orb can react in sync.
  Future<void> speak(
    String text, {
    void Function()? onStart,
    void Function()? onComplete,
    void Function(double amplitude)? onAmplitude,
  }) async {
    _tts.setStartHandler(() => onStart?.call());
    _tts.setCompletionHandler(() => onComplete?.call());

    // flutter_tts doesn't expose true waveform amplitude on all platforms,
    // so we simulate natural mouth-movement style pulsing during playback
    // using word-boundary progress callbacks as a proxy for "still speaking."
    _tts.setProgressHandler((text, start, end, word) {
      final pseudoAmplitude = 0.4 + (word.length % 5) * 0.12;
      onAmplitude?.call(pseudoAmplitude.clamp(0.0, 1.0));
    });

    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async => _tts.stop();
}
