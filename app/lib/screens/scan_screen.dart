import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/document_reader.dart';
import '../services/ocr/ocr_service.dart';
import '../widgets/app_scope.dart';
import '../main.dart' show brandGradient;
import 'result_screen.dart';
import 'scan_report_screen.dart';
import 'xray_screen.dart';

class ScanScreen extends StatefulWidget {
  final VoidCallback onSaved;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenMedicines;
  final VoidCallback onOpenSettings;
  const ScanScreen({
    super.key,
    required this.onSaved,
    required this.onOpenHistory,
    required this.onOpenMedicines,
    required this.onOpenSettings,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _picker = ImagePicker();
  Uint8List? _preview;
  String? _fileName;
  bool _busy = false;
  String _stage = '';
  String? _error;

  static const _extensions = ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'bmp', 'heic'];

  Future<void> _upload() async {
    setState(() => _error = null);
    final List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        dialogTitle: 'Choose a lab report (PDF or image)',
        type: FileType.custom,
        allowedExtensions: _extensions,
      );
    } catch (e) {
      setState(() => _error = 'Could not open the file picker: $e');
      return;
    }
    if (files.isEmpty || !mounted) return;
    await _process(files.first.xFile, files.first.name);
  }

  Future<void> _camera() async {
    setState(() => _error = null);
    XFile? file;
    try {
      file = await _picker.pickImage(source: ImageSource.camera, maxWidth: 2400, imageQuality: 92);
    } catch (e) {
      setState(() => _error = 'Could not open the camera: $e');
      return;
    }
    if (file == null || !mounted) return;
    await _process(file, file.name);
  }

  Future<void> _process(XFile file, String name) async {
    final state = AppScope.read(context);
    final bytes = await file.readAsBytes();
    final isPdf = DocumentReader.isPdf(name, file.mimeType);
    setState(() {
      _preview = isPdf ? null : bytes;
      _fileName = name;
      _busy = true;
      _stage = isPdf ? 'Reading your PDF…' : 'Reading text from your photo…';
    });
    final sw = Stopwatch()..start();
    try {
      final out = await state.reader.read(file);
      sw.stop();
      if (!mounted) return;
      setState(() => _stage = 'Finding your test values…');
      await _openResult(out.text, 'Read with ${out.engine} in ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s');
    } on OcrUnavailable catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Sorry, that file could not be read. ($e)');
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
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Copy the results table from a PDF or email and paste it here.',
                style: TextStyle(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 10,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Haemoglobin  11.2  g/dL  13.0 - 17.0\nFasting Glucose  126  mg/dL  70 - 100',
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Analyse')),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    await _openResult(text, 'From pasted text');
  }

  Future<void> _openResult(String text, String note) async {
    final state = AppScope.read(context);
    var report = state.newReport(text);
    // Name the report after the uploaded file ("blood_test_march.pdf" -> "blood test march").
    final base = (_fileName ?? '').replaceFirst(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();
    if (base.isNotEmpty && base.length <= 40 && !RegExp(r'^(img|image|scan|photo)?\s*\d+$', caseSensitive: false).hasMatch(base)) {
      report = report.copyWith(title: base[0].toUpperCase() + base.substring(1));
    }
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ResultScreen(report: report, isNew: true, note: note),
    ));
    if (!mounted) return;
    setState(() {
      _preview = null;
      _fileName = null;
    });
    if (saved == true) widget.onSaved();
  }

  void _openScanReport() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanReportScreen()));

  void _openXray() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => XrayScreen(onOpenSettings: widget.onOpenSettings, onExplainReport: _openScanReport)));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final canCamera = _picker.supportsImageSource(ImageSource.camera);
    final latest = state.reports.isEmpty ? null : state.reports.first;

    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final left = <Widget>[
              FadeSlideIn(
                delayMs: 80,
                child: _UploadCard(
                  busy: _busy,
                  stage: _stage,
                  preview: _preview,
                  fileName: _fileName,
                  canCamera: canCamera,
                  onUpload: _upload,
                  onCamera: _camera,
                  onPaste: _pasteText,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Icon(Icons.error_outline_rounded, color: cs.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: TextStyle(color: cs.onErrorContainer))),
                  ]),
                ),
              ],
    ];
    final right = <Widget>[
              if (!wide) const SizedBox(height: 24),
              const FadeSlideIn(delayMs: 160, child: SectionTitle('More tools')),
              FadeSlideIn(
                delayMs: 200,
                child: _QuickGrid(children: [
                  _QuickAction(
                    icon: Icons.medical_information_rounded,
                    color: const Color(0xFF2563EB),
                    title: 'X-ray check',
                    subtitle: 'Chest, teeth and bones',
                    onTap: _openXray,
                  ),
                  _QuickAction(
                    icon: Icons.article_rounded,
                    color: const Color(0xFF7C3AED),
                    title: 'Scan report',
                    subtitle: 'CT, MRI, ultrasound explained',
                    onTap: _openScanReport,
                  ),
                  _QuickAction(
                    icon: Icons.medication_rounded,
                    color: const Color(0xFFDB2777),
                    title: 'Medicines',
                    subtitle: 'Uses, side effects',
                    onTap: widget.onOpenMedicines,
                  ),
                ]),
              ),
              if (latest != null) ...[
                const SizedBox(height: 24),
                SectionTitle('Your latest report',
                    trailing: TextButton(onPressed: widget.onOpenHistory, child: const Text('See all'))),
                FadeSlideIn(delayMs: 240, child: _LatestCard(report: latest)),
              ],
              const SizedBox(height: 24),
              const FadeSlideIn(delayMs: 260, child: SectionTitle('How it works')),
              const FadeSlideIn(delayMs: 300, child: _HowItWorks()),
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: EdgeInsets.fromLTRB(wide ? 40 : 20, wide ? 32 : 16, wide ? 40 : 20, wide ? 40 : 120), children: [
          Constrained(
            maxWidth: wide ? 1240 : 760,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FadeSlideIn(child: _Header(wide: wide)),
              SizedBox(height: wide ? 28 : 20),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 11, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
                  const SizedBox(width: 28),
                  Expanded(flex: 10, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
                ])
              else ...[...left, ...right],
              const SizedBox(height: 20),
              Row(children: [
                Icon(Icons.memory_rounded, size: 16, color: cs.primary),
                const SizedBox(width: 6),
                Expanded(child: Text('Reading engine: ${state.ocr.localEngineName}', style: tt.bodySmall)),
              ]),
              const SizedBox(height: 10),
              const DisclaimerNote(),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final bool wide;
  const _Header({this.wide = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    final state = AppScope.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(greeting, style: tt.titleSmall?.copyWith(color: cs.onSurfaceVariant))),
        GlassCard(
          radius: 22,
          child: IconButton(
            tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: () => state.setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => RotationTransition(turns: a, child: FadeTransition(opacity: a, child: c)),
              child: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, key: ValueKey(dark)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GlassCard(
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.lock_rounded, size: 16, color: cs.primary),
            const SizedBox(width: 6),
            Text('Private', style: tt.labelLarge?.copyWith(color: cs.primary)),
          ]),
        ),
      ]),
      const SizedBox(height: 6),
      if (wide)
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Understand your '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => brandGradient.createShader(r),
                child: Text('health reports', style: tt.displaySmall),
              ),
            ),
          ]),
          style: tt.displaySmall,
        )
      else ...[
        Text('Understand your', style: tt.headlineMedium),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => brandGradient.createShader(r),
          child: Text('health reports', style: tt.headlineMedium),
        ),
      ],
      if (wide) ...[
        const SizedBox(height: 6),
        Text('Lab results, X-rays, scan reports and medicines, explained in plain words. Private and offline.',
            style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
      ],
    ]);
  }
}

class _QuickGrid extends StatelessWidget {
  final List<Widget> children;
  const _QuickGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 440 ? children.length : 2;
      final w = (c.maxWidth - (cols - 1) * 12) / cols;
      return Wrap(spacing: 12, runSpacing: 12, children: [for (final x in children) SizedBox(width: w, child: x)]);
    });
  }
}

class _UploadCard extends StatelessWidget {
  final bool busy, canCamera;
  final String stage;
  final Uint8List? preview;
  final String? fileName;
  final VoidCallback onUpload, onCamera, onPaste;
  const _UploadCard({
    required this.busy,
    required this.stage,
    required this.preview,
    required this.fileName,
    required this.canCamera,
    required this.onUpload,
    required this.onCamera,
    required this.onPaste,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return GlassCard(
      radius: 28,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          for (final c in brandGradient.colors) c.withValues(alpha: dark ? 0.62 : 0.92),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: busy ? null : onUpload,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: MediaQuery.sizeOf(context).width >= 1000 ? 300 : 200,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: busy
                ? Stack(fit: StackFit.expand, children: [
                    if (preview != null) Opacity(opacity: 0.35, child: Image.memory(preview!, fit: BoxFit.cover)),
                    Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(
                        width: 40, height: 40,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                      ),
                      const SizedBox(height: 16),
                      Text(stage, style: tt.titleSmall?.copyWith(color: Colors.white)),
                      if (fileName != null) ...[
                        const SizedBox(height: 4),
                        Text(fileName!, style: tt.bodySmall?.copyWith(color: Colors.white70)),
                      ],
                    ]),
                  ])
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle),
                      child: const Icon(Icons.upload_file_rounded, color: Colors.white, size: 32),
                    ),
                    const SizedBox(height: 14),
                    Text('Upload your report', style: tt.titleMedium?.copyWith(color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('PDF, JPG or PNG', style: tt.bodySmall?.copyWith(color: Colors.white70)),
                  ]),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: busy ? null : onUpload,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF3730A3),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              ),
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('Upload file', maxLines: 1, softWrap: false),
            ),
          ),
          if (canCamera) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onCamera,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
                ),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Take photo', maxLines: 1, softWrap: false),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        Center(
          child: TextButton.icon(
            onPressed: busy ? null : onPaste,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: const Text('or paste report text'),
          ),
        ),
        if (!busy) Center(child: Text('Your report is read on this device', style: tt.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)))),
      ]),
    );
  }
}

class _LatestCard extends StatelessWidget {
  final Report report;
  const _LatestCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final abnormal = report.abnormalCount;
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: report))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            IconBadge(Icons.description_rounded, color: abnormal > 0 ? statusStyle(context, ResultStatus.high).fg : cs.primary, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(report.title, style: tt.titleMedium),
                const SizedBox(height: 2),
                Text('${formatDate(report.takenAt)} · ${report.results.length} tests', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 8),
                abnormal == 0
                    ? const StatusChip(ResultStatus.normal)
                    : Text('$abnormal need attention',
                        style: TextStyle(color: statusStyle(context, ResultStatus.high).fg, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.outline),
          ]),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (Icons.upload_file_rounded, 'Upload', 'A photo, image or PDF of your report'),
      (Icons.document_scanner_rounded, 'Read', 'Values like haemoglobin and glucose are found'),
      (Icons.lightbulb_rounded, 'Understand', 'See what is normal and what each result means'),
    ];
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 560;
      final cards = [
        for (var i = 0; i < steps.length; i++)
          _StepCard(n: i + 1, icon: steps[i].$1, title: steps[i].$2, text: steps[i].$3),
      ];
      if (wide) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: cards[i]),
          ],
        ]);
      }
      return Column(children: [
        for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 10), cards[i]],
      ]);
    });
  }
}

class _StepCard extends StatelessWidget {
  final int n;
  final IconData icon;
  final String title, text;
  const _StepCard({required this.n, required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n. $title', style: tt.titleSmall),
              const SizedBox(height: 2),
              Text(text, style: tt.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.color, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconBadge(icon, color: color),
            const SizedBox(height: 10),
            Text(title, style: tt.titleSmall),
            Text(subtitle, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}
