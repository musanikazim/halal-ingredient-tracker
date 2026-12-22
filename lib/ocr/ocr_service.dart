import 'dart:io';

import 'package:flutter/services.dart';

class OcrException implements Exception {
  const OcrException(this.message);
  final String message;

  @override
  String toString() => 'OcrException: $message';
}

/// On-device text recognition: ML Kit's bundled model on Android and Apple
/// Vision on iOS.
class OcrService {
  const OcrService();

  static const _channel = MethodChannel('halal_ingredient_checker/ocr');

  /// Reads the text in the photo at [path], then deletes the photo whether or
  /// not reading worked.
  Future<String> readAndDelete(String path) async {
    try {
      final text = await _channel.invokeMethod<String>('recognize', {
        'path': path,
      });
      return text ?? '';
    } on PlatformException catch (e) {
      throw OcrException(e.message ?? e.code);
    } finally {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
    }
  }
}
