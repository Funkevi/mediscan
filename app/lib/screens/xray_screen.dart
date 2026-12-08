import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../widgets/app_scope.dart';

/// Chest X-ray screening through the MediScan server's open research model.
class XrayScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;
  const XrayScreen({super.key, required this.onOpenSettings});

  @override
  State<XrayScreen> createState() => _XrayScreenState();
}

class _XrayScreenState extends State<XrayScreen> {
  Uint8List? _image;
  String _name = 'xray.png';
  bool _busy = false;
  String? _error;
  XrayResult? _result;

  Future<void> _pick() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Choose a chest X-ray image',
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'bmp'],
      );
      if (files.isEmpty) return;
      _set(await files.first.xFile.readAsBytes(), files.first.name);
    } catch (e) {
      setState(() => _error = 'Could not open the file picker: $e');
    }
  }

  Future<void> _camera() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2048, imageQuality: 95);
      if (f == null) return;
      _set(await f.readAsBytes(), f.name);
    } catch (e) {
      setState(() => _error = 'Could not open the camera: $e');
    }
  }

  void _set(Uint8List bytes, String name) => setState(() {
        _image = bytes;
        _name = name;
        _result = null;
        _error = null;
      });

  Future<void> _analyse() async {
    final img = _image;
    if (img == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await AppScope.read(context).api.xray(img, _name);
      if (mounted) setState(() => _result = r);
    } on XrayRejected catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not reach the MediScan server. ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final result = _result;
    final canCamera = Theme.of(context).platform == TargetPlatform.android ||
        Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      appBar: AppBar(title: const Text('Chest X-ray check')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Notice(),
            const SizedBox(height: 12),
            if (!state.api.isConfigured)
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const IconBadge(Icons.dns_rounded),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Connect a MediScan server', style: tt.titleMedium)),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                    'The X-ray model is too large to run inside the app, so the image is checked by your own '
                    'MediScan server. Add its address in Settings (the server needs the optional X-ray model installed).',
                    style: tt.bodyMedium?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenSettings();
                    },
                    icon: const Icon(Icons.settings_rounded),
                    label: const Text('Open Settings'),
                  ),
                ]),
              )
            else ...[
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_image != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        color: Colors.black,
                        height: 280,
                        child: Image.memory(_image!, fit: BoxFit.contain),
                      ),
                    )
                  else
                    Container(
                      height: 180,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.medical_information_rounded, size: 48, color: cs.primary),
                        const SizedBox(height: 8),
                        Text('Add a chest X-ray image', style: tt.titleSmall),
                        Text('Front view (PA or AP) works best', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _pick,
                        icon: const Icon(Icons.image_rounded),
                        label: Text(_image == null ? 'Choose image' : 'Change'),
                      ),
                    ),
                    if (canCamera) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _camera,
                          icon: const Icon(Icons.photo_camera_rounded),
                          label: const Text('Take photo'),
                        ),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _image == null || _busy ? null : _analyse,
                    icon: _busy
                        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.search_rounded),
                    label: Text(_busy ? 'Checking the X-ray…' : 'Check X-ray'),
                  ),
                ]),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                GlassCard(
                  color: cs.errorContainer.withValues(alpha: 0.85),
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Icon(Icons.error_outline_rounded, color: cs.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: TextStyle(color: cs.onErrorContainer))),
                  ]),
                ),
              ],
              if (result != null) ...[const SizedBox(height: 16), _Results(result: result)],
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Notice extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final st = statusStyle(context, ResultStatus.low);
    return GlassCard(
      color: st.bg.withValues(alpha: 0.8),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_rounded, color: st.fg),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'This is a screening aid, not a diagnosis. An open research model looks for 18 common chest '
            'findings. It can miss problems or flag ones that are not there, and it only understands chest X-rays. '
            'Always have a radiologist or doctor read your X-ray.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
        ),
      ]),
    );
  }
}

class _Results extends StatelessWidget {
  final XrayResult result;
  const _Results({required this.result});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final flagged = result.findings.where((f) => f.level != 'unlikely').toList();
    final rest = result.findings.where((f) => f.level == 'unlikely').toList();
    final ok = statusStyle(context, ResultStatus.normal);
    final warn = statusStyle(context, ResultStatus.high);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          IconBadge(flagged.isEmpty ? Icons.check_circle_rounded : Icons.flag_rounded,
              color: flagged.isEmpty ? ok.fg : warn.fg, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                flagged.isEmpty
                    ? 'Nothing clearly flagged'
                    : '${flagged.length} finding${flagged.length == 1 ? '' : 's'} to discuss with a doctor',
                style: tt.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                flagged.isEmpty
                    ? 'The model did not find any of the 18 findings it checks for. This does not rule out a problem.'
                    : 'The model saw signs that may match the findings below. Only a doctor can confirm them.',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.4),
              ),
            ]),
          ),
        ]),
      ),
      for (final f in flagged) ...[const SizedBox(height: 10), _FindingTile(finding: f)],
      const SizedBox(height: 14),
      GlassCard(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: Icon(Icons.checklist_rounded, color: ok.fg),
            title: Text('Not seen (${rest.length})'),
            subtitle: const Text('Other findings the model checked'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              for (final f in rest)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text(f.name, style: tt.bodyMedium)),
                    SizedBox(width: 90, child: _ScoreBar(score: f.probability, color: ok.fg)),
                  ]),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('What to do next', style: tt.titleMedium),
          const SizedBox(height: 8),
          Text(
            '• Share the X-ray and the radiologist\'s report with your doctor.\n'
            '• Get urgent care for chest pain, sudden breathlessness, coughing blood or high fever.\n'
            '• Model: ${result.model} (TorchXRayVision).',
            style: tt.bodyMedium?.copyWith(height: 1.6),
          ),
        ]),
      ),
    ]);
  }
}

class _FindingTile extends StatelessWidget {
  final XrayFinding finding;
  const _FindingTile({required this.finding});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final likely = finding.level == 'likely';
    final st = statusStyle(context, likely ? ResultStatus.high : ResultStatus.low);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(finding.name, style: tt.titleSmall)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: st.bg, borderRadius: BorderRadius.circular(20)),
            child: Text(likely ? 'Likely' : 'Possible',
                style: TextStyle(color: st.fg, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 10),
        _ScoreBar(score: finding.probability, color: st.fg),
        const SizedBox(height: 10),
        Text(finding.about, style: tt.bodyMedium?.copyWith(height: 1.45)),
      ]),
    );
  }
}

/// Model score with the decision point (0.5) marked.
class _ScoreBar extends StatelessWidget {
  final double score;
  final Color color;
  const _ScoreBar({required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 8,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return Stack(children: [
          Container(decoration: BoxDecoration(color: cs.outlineVariant.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8))),
          Container(
            width: w * score.clamp(0.02, 1.0),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
          ),
          Positioned(left: w * 0.5 - 1, top: 0, bottom: 0, child: Container(width: 2, color: cs.onSurface.withValues(alpha: 0.35))),
        ]);
      }),
    );
  }
}
