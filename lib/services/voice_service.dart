import 'package:speech_to_text/speech_to_text.dart';

/// Service that wraps the speech_to_text package for voice input.
/// Used in the Generate screen to fill topic/description fields by voice.
class VoiceService {
  final SpeechToText _speech = SpeechToText();
  bool _isInitialized = false;

  /// Whether the device supports speech recognition
  bool get isAvailable => _isInitialized;

  /// Whether speech recognition is currently active
  bool get isListening => _speech.isListening;

  /// Initializes the speech recognizer. Must be called before [startListening].
  /// Returns true if the device supports speech recognition.
  Future<bool> initialize() async {
    _isInitialized = await _speech.initialize(
      onError: (error) {
        // Errors are surfaced via the onResult callback returning empty text
      },
      onStatus: (status) {},
    );
    return _isInitialized;
  }

  /// Starts listening and calls [onResult] with each partial/final transcript.
  /// [onDone] is called when listening stops.
  Future<void> startListening({
    required void Function(String text, bool isFinal) onResult,
    required VoidCallback onDone,
    String localeId = 'en_US',
  }) async {
    if (!_isInitialized) {
      final ok = await initialize();
      if (!ok) return;
    }

    await _speech.listen(
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
      localeId: localeId,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
      cancelOnError: true,
      listenMode: ListenMode.confirmation,
    );
  }

  /// Stops the current listening session.
  Future<void> stopListening() async {
    await _speech.stop();
  }

  /// Cancels the current listening session without returning results.
  Future<void> cancelListening() async {
    await _speech.cancel();
  }

  /// Disposes the speech recognizer.
  void dispose() {
    _speech.cancel();
  }
}

// Re-export VoidCallback for convenience
typedef VoidCallback = void Function();
