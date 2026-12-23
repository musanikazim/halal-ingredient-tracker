import 'package:flutter/services.dart';

/// A language the user can speak in.
enum SpokenLanguage {
  english('en-US'),
  urdu('ur-PK');

  const SpokenLanguage(this.tag);
  final String tag;
}

/// What the phone can do with a language.
enum SpeechSupport {
  /// Recognised on the phone. No sound leaves it.
  offline,

  /// The phone can recognise it offline after downloading a language file.
  download,

  /// Only through the phone's speech service, which may use the internet.
  service,

  /// Not at all.
  none,
}

enum SpeechProblem {
  denied,
  nothingHeard,
  language,
  network,
  failed;

  static SpeechProblem parse(String code) => values.asNameMap()[code] ?? failed;
}

class SpeechException implements Exception {
  const SpeechException(this.problem);
  final SpeechProblem problem;

  @override
  String toString() => 'SpeechException: ${problem.name}';
}

/// The phone's own speech recognition: `SpeechRecognizer` on Android and
/// `SFSpeechRecognizer` on iOS. The app keeps no recording.
class SpeechService {
  const SpeechService();

  static const _channel = MethodChannel('halal_ingredient_checker/speech');

  /// Asks for the microphone if needed, then finds out what the phone offers.
  Future<SpeechSupport> support(SpokenLanguage language) async {
    final name = await _call<String>('support', {'language': language.tag});
    return SpeechSupport.values.byName(name!);
  }

  /// Listens to one sentence and returns the phone's guesses, best first.
  ///
  /// With [offline] the sound stays on the phone, or this fails.
  Future<List<String>> listen(
    SpokenLanguage language, {
    required bool offline,
  }) async {
    final guesses = await _call<List<Object?>>('listen', {
      'language': language.tag,
      'offline': offline,
    });
    return guesses!.cast<String>();
  }

  /// Asks the phone to download its offline file for [language].
  Future<void> download(SpokenLanguage language) =>
      _call<void>('download', {'language': language.tag});

  /// Ends listening early. What was said so far is still recognised.
  Future<void> stop() => _call<void>('stop', const {});

  /// Ends listening and throws away what was said.
  Future<void> cancel() => _call<void>('cancel', const {});

  static Future<T?> _call<T>(String method, Map<String, Object> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      throw SpeechException(SpeechProblem.parse(e.code));
    }
  }
}
