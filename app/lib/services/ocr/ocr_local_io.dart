import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'ocr_service.dart';

String get engineName {
  if (Platform.isAndroid || Platform.isIOS) return 'ML Kit (on-device)';
  return 'Tesseract (local)';
}

Future<String> recognizeLocally(XFile image) async {
  if (Platform.isAndroid || Platform.isIOS) {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(image.path));
      return _linesInReadingOrder(result);
    } finally {
      await recognizer.close();
    }
  }
  return _tesseractCli(image.path);
}

/// ML Kit returns blocks per column, so a table row ("Haemoglobin ... 13.5 ... g/dL")
/// gets split up. Rebuild rows by grouping text lines with a similar vertical centre.
String _linesInReadingOrder(RecognizedText result) {
  final lines = [for (final b in result.blocks) ...b.lines]
    ..sort((a, b) => a.boundingBox.center.dy.compareTo(b.boundingBox.center.dy));
  final rows = <List<TextLine>>[];
  for (final l in lines) {
    final h = l.boundingBox.height;
    if (rows.isNotEmpty &&
        (rows.last.first.boundingBox.center.dy - l.boundingBox.center.dy).abs() < h * 0.6) {
      rows.last.add(l);
    } else {
      rows.add([l]);
    }
  }
  return rows.map((r) {
    r.sort((a, b) => a.boundingBox.left.compareTo(b.boundingBox.left));
    return r.map((l) => l.text).join('  ');
  }).join('\n');
}

Future<String> _tesseractCli(String path) async {
  final candidates = <String>[
    'tesseract',
    if (Platform.isWindows) r'C:\Program Files\Tesseract-OCR\tesseract.exe',
    if (Platform.isMacOS) '/opt/homebrew/bin/tesseract',
    if (Platform.isMacOS) '/usr/local/bin/tesseract',
  ];
  for (final exe in candidates) {
    try {
      final r = await Process.run(exe, [path, 'stdout', '--psm', '6']);
      if (r.exitCode == 0) return r.stdout as String;
    } on ProcessException {
      continue;
    }
  }
  throw OcrUnavailable(
      'No on-device OCR engine found. Install Tesseract (see README) or set a server URL in Settings.');
}
