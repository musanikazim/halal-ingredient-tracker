import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';

import '../core/layout.dart';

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
  /// not reading worked. There may be several readings of the same photo. The
  /// picture itself is returned for the next screen and
  /// exists only in memory.
  Future<(List<PhotoText>, Uint8List)> readAndDelete(String path) async {
    final file = File(path);
    try {
      final readings = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'recognize',
        {'path': path},
      );
      if (readings == null) throw const OcrException('No answer');
      return (readings.map(_parse).toList(), await file.readAsBytes());
    } on PlatformException catch (e) {
      throw OcrException(e.message ?? e.code);
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  }

  static PhotoText _parse(Map<Object?, Object?> photo) => PhotoText(
    width: (photo['width']! as num).toDouble(),
    height: (photo['height']! as num).toDouble(),
    lines: [
      for (final line
          in (photo['lines']! as List).cast<Map<Object?, Object?>>())
        TextLine(line['text']! as String, _corners(line['corners']! as List)),
    ],
  );

  /// x and y of each corner, one after the other.
  static List<Point<double>> _corners(List<Object?> v) => [
    for (var i = 0; i + 1 < v.length; i += 2)
      Point((v[i]! as num).toDouble(), (v[i + 1]! as num).toDouble()),
  ];
}
