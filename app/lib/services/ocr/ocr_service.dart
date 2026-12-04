import 'package:image_picker/image_picker.dart';

import '../api_client.dart';
import 'ocr_local_io.dart' if (dart.library.js_interop) 'ocr_local_web.dart' as local;

class OcrUnavailable implements Exception {
  final String message;
  OcrUnavailable(this.message);
  @override
  String toString() => message;
}

class OcrOutput {
  final String text;

  /// 'on-device' or 'server'.
  final String engine;
  const OcrOutput(this.text, this.engine);
}

/// Reads text from a photo.
///
/// - Android / iOS: Google ML Kit text recognition (an on-device TFLite model).
/// - Web: tesseract.js running in the browser (WebAssembly).
/// - Windows / macOS / Linux: the local `tesseract` program, if installed.
/// If none of those work and a backend is set up, it falls back to the server.
class OcrService {
  final ApiClient? api;
  OcrService({this.api});

  String get localEngineName => local.engineName;

  Future<OcrOutput> recognize(XFile image) async {
    try {
      return OcrOutput(await local.recognizeLocally(image), 'on-device');
    } on OcrUnavailable catch (e) {
      final client = api;
      if (client == null || !client.isConfigured) rethrow;
      try {
        return OcrOutput(await client.ocr(await image.readAsBytes(), image.name), 'server');
      } catch (_) {
        throw OcrUnavailable('${e.message} The server OCR could not be reached either.');
      }
    }
  }
}
