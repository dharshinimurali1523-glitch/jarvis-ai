import 'package:flutter/material.dart';
import '../services/voice_service.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/holographic_orb.dart';

/// Dedicated Voice Assistant screen (Section 12). Behavior, exactly as specified:
///  1. Orb appears centered, "Listening..." label, ORB COMPLETELY STILL
///  2. On final transcript -> send to backend, stream reply
///  3. While AI speaks (TTS), orb animates reactively to the voice
///  4. When speech ends, orb eases back to idle ambient state
class VoiceScreen extends StatefulWidget {
  final String? conversationId;
  const VoiceScreen({super.key, this.conversationId});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  final VoiceService _voice = VoiceService();
  final ApiService _api = ApiService();

  OrbState _orbState = OrbState.idle;
  double _amplitude = 0.0;
  String _statusLabel = 'Tap the orb to talk';
  String _liveTranscript = '';
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    final granted = await _voice.requestMicPermission();
    if (!granted) {
      setState(() => _statusLabel = 'Microphone permission is required for voice mode');
      return;
    }
    await _voice.initSpeech();
    await _voice.configureVoice();
    setState(() => _isReady = true);
  }

  Future<void> _startListening() async {
    if (!_isReady) return;
    setState(() {
      _orbState = OrbState.listening; // stays perfectly still per spec
      _statusLabel = 'Listening…';
      _liveTranscript = '';
    });

    await _voice.startListening(
      onResult: (text, isFinal) {
        setState(() => _liveTranscript = text);
        if (isFinal && text.trim().isNotEmpty) {
          _handleFinalTranscript(text.trim());
        }
      },
    );
  }

  Future<void> _handleFinalTranscript(String text) async {
    setState(() {
      _statusLabel = 'Thinking…';
    });

    String fullReply = '';
    try {
      final stream = _api.sendMessageStream(message: text, conversationId: widget.conversationId);
      await for (final chunk in stream) {
        fullReply += chunk;
      }
    } catch (e) {
      fullReply = "Sorry, I couldn't reach the server just now. Please try again.";
    }

    if (!mounted) return;
    setState(() {
      _orbState = OrbState.speaking;
      _statusLabel = 'Speaking…';
    });

    await _voice.speak(
      fullReply,
      onAmplitude: (amp) {
        if (mounted) setState(() => _amplitude = amp);
      },
      onComplete: () {
        if (!mounted) return;
        setState(() {
          _orbState = OrbState.idle;
          _statusLabel = 'Tap the orb to talk';
          _amplitude = 0.0;
        });
      },
    );
  }

  Future<void> _interrupt() async {
    // Voice interruption / barge-in (Section 4): stop TTS immediately
    // and start listening again.
    await _voice.stopSpeaking();
    await _startListening();
  }

  @override
  void dispose() {
    _voice.stopListening();
    _voice.stopSpeaking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: 8,
                left: 8,
                child: IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textLight, size: 32),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: _orbState == OrbState.speaking ? _interrupt : _startListening,
                      child: HolographicOrb(state: _orbState, amplitude: _amplitude),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      _statusLabel,
                      style: const TextStyle(
                        color: AppColors.textMutedLight,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    if (_liveTranscript.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                        child: Text(
                          _liveTranscript,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textLight, fontSize: 18),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
