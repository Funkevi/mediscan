import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/ocr/ocr_service.dart';
import '../widgets/app_scope.dart';
import 'result_screen.dart';

class ScanScreen extends StatefulWidget {
  final VoidCallback onSaved;
  const ScanScreen({super.key, required this.onSaved});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _picker = ImagePicker();
  Uint8List? _preview;
  bool _busy = false;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    setState(() => _error = null);
    final XFile? file;
    try {
      file = await _picker.pickImage(source: source, maxWidth: 2400, imageQuality: 92);
    } catch (e) {
      setState(() => _error = 'Could not open the ${source.name}: $e');
      return;
    }
    if (file == null || !mounted) return;
    final state = AppScope.read(context);
    final bytes = await file.readAsBytes();
    setState(() {
      _preview = bytes;
      _busy = true;
    });
    final sw = Stopwatch()..start();
    try {
      final out = await state.ocr.recognize(file);
      sw.stop();
      if (!mounted) return;
      await _openResult(out.text, '${out.engine} OCR + parsing in ${sw.elapsedMilliseconds} ms');
    } on OcrUnavailable catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Reading the image failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteText() async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste report text'),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: ctrl,
            maxLines: 12,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Haemoglobin  11.2  g/dL  13.0 - 17.0\nFasting Glucose  126  mg/dL  70 - 100',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Analyse')),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    await _openResult(text, 'Pasted text');
  }

  Future<void> _openResult(String text, String note) async {
    final state = AppScope.read(context);
    final report = state.newReport(text);
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ResultScreen(report: report, isNew: true, note: note),
    ));
    if (saved == true) {
      setState(() => _preview = null);
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final canCamera = _picker.supportsImageSource(ImageSource.camera);

    return Scaffold(
      appBar: AppBar(title: const Text('MediScan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Read a lab report', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              'Take a photo of a blood test report. MediScan reads it on your device, finds values like '
              'haemoglobin and glucose, flags anything outside the usual range and explains it in plain words.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            Container(
              height: 260,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(fit: StackFit.expand, children: [
                if (_preview != null)
                  Image.memory(_preview!, fit: BoxFit.contain)
                else
                  Icon(Icons.receipt_long_outlined, size: 72, color: cs.outline),
                if (_busy)
                  Container(
                    color: cs.surface.withValues(alpha: 0.7),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Reading report...'),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
              if (canCamera)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Take photo'),
                ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.image_outlined),
                label: const Text('Choose image'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pasteText,
                icon: const Icon(Icons.content_paste),
                label: const Text('Paste text'),
              ),
            ]),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Card(
                color: cs.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_error!, style: TextStyle(color: cs.onErrorContainer)),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(children: [
              Icon(Icons.offline_bolt_outlined, size: 18, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text('OCR engine: ${state.ocr.localEngineName}',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ]),
            const SizedBox(height: 8),
            Text(disclaimer, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.outline)),
          ]),
        ),
      ),
    );
  }
}
