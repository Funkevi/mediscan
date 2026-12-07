import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:pdfrx/pdfrx.dart';

import 'ocr/ocr_service.dart';

/// Turns any supported upload (photo, image file or PDF) into report text.
///
/// - Digital PDFs (most lab PDFs): text is read straight from the file, which
///   is instant and exact; table rows are rebuilt from text positions.
/// - Scanned PDFs: pages are rendered to images and sent through OCR.
/// - Images: OCR.
class DocumentReader {
  final OcrService ocr;
  DocumentReader(this.ocr);

  static const maxPdfPages = 10;
  static const maxOcrPages = 5;
  static bool _pdfReady = false;

  static bool isPdf(String name, String? mime) =>
      name.toLowerCase().endsWith('.pdf') || mime == 'application/pdf';

  Future<OcrOutput> read(XFile file) async {
    final bytes = await file.readAsBytes();
    if (isPdf(file.name, file.mimeType) || _looksLikePdf(bytes)) return _readPdf(bytes, file.name);
    return ocr.recognize(file);
  }

  static bool _looksLikePdf(Uint8List b) =>
      b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46; // %PDF

  Future<OcrOutput> _readPdf(Uint8List bytes, String name) async {
    if (!_pdfReady) {
      await pdfrxFlutterInitialize();
      _pdfReady = true;
    }
    final doc = await PdfDocument.openData(bytes, sourceName: name);
    try {
      final pages = doc.pages.take(maxPdfPages).toList();
      final buffer = StringBuffer();
      for (final page in pages) {
        buffer.writeln(_rowsFromText(await page.loadStructuredText()));
      }
      final text = buffer.toString();
      if (text.replaceAll(RegExp(r'\s'), '').length >= 20) {
        return OcrOutput(text, 'PDF text');
      }

      // No text layer: it's a scan. Render pages and OCR them.
      final ocrText = StringBuffer();
      var engine = 'on-device';
      for (final page in pages.take(maxOcrPages)) {
        final png = await _renderPng(page);
        if (png == null) continue;
        final out = await ocr.recognize(
            XFile.fromData(png, mimeType: 'image/png', name: 'page-${page.pageNumber}.png'));
        engine = out.engine;
        ocrText.writeln(out.text);
      }
      return OcrOutput(ocrText.toString(), '$engine (scanned PDF)');
    } finally {
      await doc.dispose();
    }
  }

  /// PDF text often comes out column by column. Group fragments that share a
  /// baseline into one line, left to right, so "Haemoglobin 11.2 g/dL" stays together.
  static String _rowsFromText(PdfPageText t) {
    final frags = t.fragments.where((f) => f.text.trim().isNotEmpty).toList();
    if (frags.isEmpty) return t.fullText;
    double mid(PdfPageTextFragment f) => (f.bounds.top + f.bounds.bottom) / 2;
    double h(PdfPageTextFragment f) => (f.bounds.top - f.bounds.bottom).abs();
    frags.sort((a, b) => mid(b).compareTo(mid(a))); // PDF y grows upwards
    final rows = <List<PdfPageTextFragment>>[];
    for (final f in frags) {
      if (rows.isNotEmpty && (mid(rows.last.first) - mid(f)).abs() < h(f) * 0.5) {
        rows.last.add(f);
      } else {
        rows.add([f]);
      }
    }
    return rows.map((r) {
      r.sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
      return r.map((f) => f.text.trim()).join('  ');
    }).join('\n');
  }

  static Future<Uint8List?> _renderPng(PdfPage page) async {
    final scale = 2200 / page.width; // ~250 DPI for an A4 page: good for OCR
    final w = (page.width * scale).round(), h = (page.height * scale).round();
    final img = await page.render(
        width: w, height: h, fullWidth: w.toDouble(), fullHeight: h.toDouble(), backgroundColor: 0xffffffff);
    if (img == null) return null;
    try {
      final uiImage = await img.createImage();
      final data = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      uiImage.dispose();
      return data?.buffer.asUint8List();
    } finally {
      img.dispose();
    }
  }
}
