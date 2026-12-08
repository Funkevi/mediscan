import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../widgets/app_scope.dart';

/// Which kind of X-ray the server should check.
enum ScanPart {
  chest(
    'chest',
    'Chest',
    Icons.monitor_heart_rounded,
    Color(0xFF2563EB),
    'Lungs and heart, 18 findings',
    'Add a chest X-ray image',
    'Front view (PA or AP) works best',
  ),
  dental(
    'dental',
    'Teeth',
    Icons.mood_rounded,
    Color(0xFF0891B2),
    'Panoramic dental X-ray',
    'Add a panoramic dental X-ray (OPG)',
    'The wide view that shows all your teeth',
  ),
  bone(
    'bone',
    'Bones',
    Icons.accessibility_new_rounded,
    Color(0xFFEA580C),
    'Hand, leg, hip, shoulder',
    'Add a bone X-ray',
    'Hand, wrist, arm, leg, ankle, hip or shoulder',
  );

  final String api, label, subtitle, addTitle, addHint;
  final IconData icon;
  final Color color;
  const ScanPart(this.api, this.label, this.icon, this.color, this.subtitle, this.addTitle, this.addHint);
}

/// X-ray screening through the MediScan server's open models: chest, teeth
/// (panoramic) and bones. Other body parts go to the report explainer.
class XrayScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;
  final VoidCallback onExplainReport;
  final ScanPart initialPart;
  const XrayScreen({
    super.key,
    required this.onOpenSettings,
    required this.onExplainReport,
    this.initialPart = ScanPart.chest,
  });

  @override
  State<XrayScreen> createState() => _XrayScreenState();
}

class _XrayScreenState extends State<XrayScreen> {
  Uint8List? _image;
  String _name = 'xray.png';
  bool _busy = false;
  String? _error;
  XrayResult? _result;
  late ScanPart _part = widget.initialPart;

  Future<void> _pick() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Choose an X-ray image',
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
      final r = await AppScope.read(context).api.xray(img, _name, bodyPart: _part.api);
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
    final wide = isWide(context);
    final canCamera =
        Theme.of(context).platform == TargetPlatform.android || Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      appBar: AppBar(title: const Text('X-ray check')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(wide ? 40 : 20, wide ? 16 : 4, wide ? 40 : 20, 40),
        children: [
          Constrained(
            maxWidth: wide ? 1240 : 760,
            child: TwoPane(
              right: result != null
                  ? FadeSlideIn(
                      key: ObjectKey(result),
                      child: _Results(result: result),
                    )
                  : (wide && state.api.isConfigured
                        ? ResultPlaceholder(
                            icon: _part.icon,
                            title: 'Results appear here',
                            message: 'Choose the body part, add an X-ray image and press Check X-ray.',
                          )
                        : null),
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PartPicker(
                    selected: _part,
                    onSelected: (p) => setState(() {
                      _part = p;
                      _result = null;
                      _error = null;
                    }),
                    onOther: widget.onExplainReport,
                  ),
                  const SizedBox(height: 14),
                  _Notice(part: _part),
                  const SizedBox(height: 12),
                  if (!state.api.isConfigured)
                    GlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const IconBadge(Icons.dns_rounded),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Connect a MediScan server', style: tt.titleMedium)),
                            ],
                          ),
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
                        ],
                      ),
                    )
                  else ...[
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_image != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                color: Colors.black,
                                height: wide ? 420 : 300,
                                child: _BoxedImage(bytes: _image!, boxes: result?.boxes ?? const []),
                              ),
                            )
                          else
                            Container(
                              height: 190,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: _part.color.withValues(alpha: 0.05),
                                border: Border.all(color: _part.color.withValues(alpha: 0.3), width: 1.5),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconBadge(_part.icon, color: _part.color, size: 64),
                                  const SizedBox(height: 12),
                                  Text(_part.addTitle, style: tt.titleSmall),
                                  Text(_part.addHint, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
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
                            ],
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _image == null || _busy ? null : _analyse,
                            icon: _busy
                                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.search_rounded),
                            label: Text(_busy ? 'Checking the X-ray…' : 'Check X-ray'),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      GlassCard(
                        color: cs.errorContainer.withValues(alpha: 0.85),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: cs.onErrorContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(_error!, style: TextStyle(color: cs.onErrorContainer)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final ScanPart part;
  const _Notice({required this.part});

  static const _text = {
    ScanPart.chest:
        'This is a screening aid, not a diagnosis. An open research model looks for 18 common chest '
        'findings. It can miss problems or flag ones that are not there. Always have a radiologist or doctor read your X-ray.',
    ScanPart.dental:
        'Screening hints only. An open research model marks possible decay, infection at the root tip '
        '(periapical lesion) and impacted teeth on panoramic X-rays. It is right about 6 times in 10, so it misses some '
        'problems and marks some healthy teeth. Only a dentist can diagnose.',
    ScanPart.bone:
        'Experimental. A model trained on the public FracAtlas set of hand, leg, hip and shoulder X-rays '
        'estimates whether a fracture may be visible. On X-rays from other hospitals it misses many fractures, '
        'especially wrist and small ones, so a "no fracture" result does not rule one out. If you have pain, '
        'swelling or cannot use the limb, see a doctor whatever the result.',
  };

  @override
  Widget build(BuildContext context) {
    final st = statusStyle(context, ResultStatus.low);
    return GlassCard(
      color: st.bg.withValues(alpha: 0.8),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_rounded, color: st.fg),
          const SizedBox(width: 10),
          Expanded(child: Text(_text[part]!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4))),
        ],
      ),
    );
  }
}

/// Chest / Teeth / Bones / Other body part.
class _PartPicker extends StatelessWidget {
  final ScanPart selected;
  final ValueChanged<ScanPart> onSelected;
  final VoidCallback onOther;
  const _PartPicker({required this.selected, required this.onSelected, required this.onOther});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      for (final p in ScanPart.values)
        _PartTile(
          icon: p.icon,
          color: p.color,
          title: p.label,
          subtitle: p.subtitle,
          selected: p == selected,
          onTap: () => onSelected(p),
        ),
      _PartTile(
        icon: Icons.article_rounded,
        color: const Color(0xFF7C3AED),
        title: 'Other',
        subtitle: 'Brain, spine, abdomen… explain the report',
        selected: false,
        onTap: onOther,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 900 ? 4 : 2;
        final w = (c.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _PartTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _PartTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: selected ? color : Colors.transparent, width: 2),
        boxShadow: selected
            ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6))]
            : null,
      ),
      child: GlassCard(
        radius: 20,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconBadge(icon, color: color, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: tt.titleSmall),
                      Text(
                        subtitle,
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle_rounded, color: color, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The X-ray with the model's marked areas drawn on top (dental only).
class _BoxedImage extends StatelessWidget {
  final Uint8List bytes;
  final List<XrayBox> boxes;
  const _BoxedImage({required this.bytes, required this.boxes});

  static const colors = {
    'caries': Color(0xFFF59E0B),
    'periapical_lesion': Color(0xFFEF4444),
    'impacted_tooth': Color(0xFF8B5CF6),
  };

  @override
  Widget build(BuildContext context) {
    final image = Image.memory(bytes, fit: BoxFit.contain);
    if (boxes.isEmpty) return image;
    return FutureBuilder<ImageInfo>(
      future: _size(image.image),
      builder: (context, snap) {
        final info = snap.data;
        if (info == null) return image;
        final iw = info.image.width.toDouble(), ih = info.image.height.toDouble();
        return FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: iw,
            height: ih,
            child: Stack(
              children: [
                Positioned.fill(child: Image.memory(bytes, fit: BoxFit.fill)),
                for (final b in boxes)
                  Positioned(
                    left: b.x * iw,
                    top: b.y * ih,
                    width: b.w * iw,
                    height: b.h * ih,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: colors[b.label] ?? Colors.amber, width: iw / 300),
                        borderRadius: BorderRadius.circular(iw / 200),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<ImageInfo> _size(ImageProvider p) {
    final c = Completer<ImageInfo>();
    final stream = p.resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener(
      (info, _) {
        if (!c.isCompleted) c.complete(info);
        stream.removeListener(l);
      },
      onError: (e, _) {
        if (!c.isCompleted) c.completeError(e);
        stream.removeListener(l);
      },
    );
    stream.addListener(l);
    return c.future;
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
    final dental = result.bodyPart == 'dental';
    final next = switch (result.bodyPart) {
      'dental' =>
        '• Book a dental check-up and show the dentist this X-ray.\n'
            '• See a dentist soon for toothache, swelling of the gum or face, or fever.\n'
            '• Coloured boxes on the image: amber = possible decay, red = possible root-tip infection, purple = impacted tooth.',
      'bone' =>
        '• Keep the limb still and see a doctor if you have pain, swelling, a deformity or cannot bear weight.\n'
            '• Small or hairline fractures are easy to miss on one view: a doctor may order more X-rays.',
      _ =>
        '• Share the X-ray and the radiologist\'s report with your doctor.\n'
            '• Get urgent care for chest pain, sudden breathlessness, coughing blood or high fever.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconBadge(
                flagged.isEmpty ? Icons.check_circle_rounded : Icons.flag_rounded,
                color: flagged.isEmpty ? ok.fg : warn.fg,
                size: 48,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      flagged.isEmpty
                          ? 'Nothing clearly flagged'
                          : '${flagged.length} finding${flagged.length == 1 ? '' : 's'} to discuss with a doctor',
                      style: tt.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      flagged.isEmpty
                          ? (result.findings.length == 1
                              ? 'The model did not find signs of ${result.findings.first.name.split(' (').first.toLowerCase()}. This does not rule out a problem.'
                              : 'The model did not find any of the ${result.findings.length} findings it checks for. This does not rule out a problem.')
                          : 'The model saw signs that may match the findings below. Only a ${dental ? 'dentist' : 'doctor'} can confirm them.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final f in flagged) ...[const SizedBox(height: 10), _FindingTile(finding: f, mark: !dental)],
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
                    child: Row(
                      children: [
                        Expanded(child: Text(f.name, style: tt.bodyMedium)),
                        SizedBox(
                          width: 90,
                          child: _ScoreBar(score: f.probability, color: ok.fg, mark: !dental),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What to do next', style: tt.titleMedium),
              const SizedBox(height: 8),
              Text('$next\n• Model: ${result.model}.', style: tt.bodyMedium?.copyWith(height: 1.6)),
            ],
          ),
        ),
      ],
    );
  }
}

class _FindingTile extends StatelessWidget {
  final XrayFinding finding;
  final bool mark;
  const _FindingTile({required this.finding, this.mark = true});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final likely = finding.level == 'likely';
    final st = statusStyle(context, likely ? ResultStatus.high : ResultStatus.low);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(finding.name, style: tt.titleSmall)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: st.bg, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  likely ? 'Likely' : 'Possible',
                  style: TextStyle(color: st.fg, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ScoreBar(score: finding.probability, color: st.fg, mark: mark),
          const SizedBox(height: 10),
          Text(finding.about, style: tt.bodyMedium?.copyWith(height: 1.45)),
        ],
      ),
    );
  }
}

/// Model score with the decision point (0.5) marked.
class _ScoreBar extends StatelessWidget {
  final double score;
  final Color color;
  final bool mark;
  const _ScoreBar({required this.score, required this.color, this.mark = true});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 8,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          return Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: cs.outlineVariant.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Container(
                width: w * score.clamp(0.02, 1.0),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
              ),
              if (mark)
                Positioned(
                  left: w * 0.5 - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: cs.onSurface.withValues(alpha: 0.35)),
                ),
            ],
          );
        },
      ),
    );
  }
}
