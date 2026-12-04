import 'dart:convert';
import 'dart:js_interop';

import 'package:image_picker/image_picker.dart';

import 'ocr_service.dart';

/// tesseract.js is loaded from web/index.html and runs in the browser.
@JS('Tesseract')
external JSObject? get _tesseractGlobal;

@JS('Tesseract.recognize')
external JSPromise<_TResult> _recognize(JSString image, JSString lang);

extension type _TResult(JSObject _) implements JSObject {
  external _TData get data;
}

extension type _TData(JSObject _) implements JSObject {
  external String get text;
}

String get engineName => 'Tesseract.js (in browser)';

Future<String> recognizeLocally(XFile image) async {
  if (_tesseractGlobal == null) {
    throw OcrUnavailable('The in-browser OCR library did not load.');
  }
  final bytes = await image.readAsBytes();
  final mime = image.mimeType ?? 'image/png';
  final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
  final result = await _recognize(dataUrl.toJS, 'eng'.toJS).toDart;
  return result.data.text;
}
