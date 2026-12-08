import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/ocr/ocr_service.dart';
import '../services/radiology_explainer.dart';
import '../widgets/app_scope.dart';

/// Explains a radiology report (X-ray, CT, MRI, ultrasound) for any body part
/// in plain words. Runs fully on the device.
class ScanReportScreen extends StatefulWidget {
  const ScanReportScreen({super.key});

  @override
  State<ScanReportScreen> createState() => _ScanReportScreenState();
}

class _ScanReportScreenState extends State<ScanReportScreen> {
  static final Future<RadiologyExplainer> _explainer = RadiologyExplainer.load();
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;
  RadiologyReport? _report;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    final reader = AppScope.read(context).reader;
    setState(() => _error = null);
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Choose a scan report (PDF or image)',
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'bmp', 'heic'],
      );
      if (files.isEmpty) return;
      setState(() => _busy = true);
      final out = await reader.read(files.first.xFile);
      _text.text = out.text;
      await _explain();
    } on OcrUnavailable catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Sorry, that file could not be read. ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _explain() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste the report text or upload the report first.');
      return;
    }
    final ex = await _explainer;
    if (!mounted) return;
    setState(() {
      _error = null;
      _report = ex.explain(text);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final r = _report;
    final wide = isWide(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Explain a scan report')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(wide ? 40 : 20, wide ? 16 : 4, wide ? 40 : 20, 40),
        children: [
          Constrained(
            maxWidth: wide ? 1240 : 760,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TwoPane(
                  right: r != null
                      ? FadeSlideIn(
                          key: ObjectKey(r),
                          child: _Explained(report: r),
                        )
                      : (wide
                            ? const ResultPlaceholder(
                                icon: Icons.auto_awesome_rounded,
                                title: 'Your explanation appears here',
                                message:
                                    'Paste or upload a radiology report and press Explain. Findings are sorted by how '
                                    'soon they need attention, with plain-word meanings.',
                              )
                            : null),
                  left: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const IconBadge(Icons.article_rounded, color: Color(0xFF7C3AED)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Any scan, any body part', style: tt.titleMedium),
                                      Text(
                                        'X-ray, CT, MRI or ultrasound reports: brain, spine, abdomen, joints and more',
                                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _text,
                              minLines: wide ? 12 : 5,
                              maxLines: wide ? 20 : 12,
                              decoration: const InputDecoration(
                                hintText:
                                    'Paste the radiologist\'s report here, for example:\n\n'
                                    'MRI LUMBAR SPINE\nFindings: Disc bulge at L4-L5 with mild narrowing of the left neural foramen. '
                                    'No fracture.\nIMPRESSION: Mild degenerative changes.',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _busy ? null : _upload,
                                    icon: const Icon(Icons.upload_file_rounded),
                                    label: const Text('Upload report'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _busy ? null : _explain,
                                    icon: _busy
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : const Icon(Icons.auto_awesome_rounded),
                                    label: Text(_busy ? 'Reading…' : 'Explain'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Read on this device. Nothing is uploaded.',
                              textAlign: TextAlign.center,
                              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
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
                  ),
                ),
                const SizedBox(height: 16),
                const DisclaimerNote(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Explained extends StatelessWidget {
  final RadiologyReport report;
  const _Explained({required this.report});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final urgent = report.at(TermLevel.urgent);
    final discuss = report.at(TermLevel.discuss);
    final watch = report.at(TermLevel.watch);
    final normal = report.at(TermLevel.normal);
    final ruledOut = report.ruledOut;
    final bad = statusStyle(context, ResultStatus.high);
    final warn = statusStyle(context, ResultStatus.low);
    final ok = statusStyle(context, ResultStatus.normal);
    final title = [
      report.modality,
      if (report.bodyPart != null && report.bodyPart!.isNotEmpty) report.bodyPart,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBadge(
                    report.hasUrgent
                        ? Icons.priority_high_rounded
                        : (discuss.isEmpty ? Icons.check_circle_rounded : Icons.forum_rounded),
                    color: report.hasUrgent ? bad.fg : (discuss.isEmpty ? ok.fg : warn.fg),
                    size: 48,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        Text(
                          report.hits.isEmpty
                              ? 'No known terms found'
                              : report.hasUrgent
                              ? 'Some findings need prompt attention'
                              : discuss.isEmpty
                              ? 'Mostly reassuring wording'
                              : '${discuss.length} finding${discuss.length == 1 ? '' : 's'} to discuss with your doctor',
                          style: tt.titleMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (report.impression != null) ...[
                const SizedBox(height: 14),
                Text('The radiologist\'s conclusion', style: tt.labelLarge?.copyWith(color: cs.primary)),
                const SizedBox(height: 4),
                Text(report.impression!, style: tt.bodyMedium?.copyWith(height: 1.45, fontStyle: FontStyle.italic)),
              ],
              if (report.hits.isEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Try pasting the full report, including the Findings and Impression sections.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
        if (report.hasUrgent) ...[
          const SizedBox(height: 12),
          GlassCard(
            color: bad.bg.withValues(alpha: 0.85),
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.local_hospital_rounded, color: bad.fg),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'The report mentions something doctors usually act on quickly. If your doctor has not already '
                    'discussed it with you, contact them today, or get urgent care if you feel unwell.',
                    style: tt.bodyMedium?.copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
        _Group(title: 'Needs prompt attention', color: bad.fg, icon: Icons.priority_high_rounded, hits: urgent),
        _Group(title: 'Discuss with your doctor', color: warn.fg, icon: Icons.forum_rounded, hits: discuss),
        _Group(title: 'Usually minor, keep an eye on', color: cs.primary, icon: Icons.visibility_rounded, hits: watch),
        _Group(title: 'Normal or reassuring', color: ok.fg, icon: Icons.check_circle_rounded, hits: normal),
        _Group(
          title: 'Ruled out (the report says these are not there)',
          color: ok.fg,
          icon: Icons.block_rounded,
          hits: ruledOut,
          collapsed: true,
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  final String title;
  final Color color;
  final IconData icon;
  final List<TermHit> hits;
  final bool collapsed;
  const _Group({
    required this.title,
    required this.color,
    required this.icon,
    required this.hits,
    this.collapsed = false,
  });

  @override
  Widget build(BuildContext context) {
    if (hits.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final tiles = [
      for (final h in hits)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(_cap(h.term.term), style: tt.titleSmall)),
                  Text(h.term.area, style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 4),
              Text(h.term.plain, style: tt.bodyMedium?.copyWith(height: 1.45)),
              const SizedBox(height: 4),
              Text(
                '“${h.sentence.trim()}”',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant, fontStyle: FontStyle.italic),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassCard(
        padding: collapsed ? EdgeInsets.zero : const EdgeInsets.all(16),
        child: collapsed
            ? Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(icon, color: color),
                  title: Text('$title (${hits.length})', style: tt.titleSmall),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: tiles,
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: color, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(title, style: tt.titleSmall?.copyWith(color: color)),
                      ),
                      Text('${hits.length}', style: tt.titleSmall?.copyWith(color: color)),
                    ],
                  ),
                  ...tiles,
                ],
              ),
      ),
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
