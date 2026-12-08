import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/medicine_service.dart';
import 'medicines_screen.dart';
import '../widgets/app_scope.dart';

class ResultScreen extends StatefulWidget {
  final Report report;
  final bool isNew;
  final String? note;
  const ResultScreen({super.key, required this.report, this.isNew = false, this.note});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late Report _report = widget.report;
  late final _title = TextEditingController(text: widget.report.title);
  bool _aiBusy = false;
  String? _aiSource;

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _report.takenAt,
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
      helpText: 'When was this test done?',
    );
    if (d != null) setState(() => _report = _report.copyWith(takenAt: d));
  }

  Future<void> _editValue(LabResult r) async {
    final ctrl = TextEditingController(text: formatNumber(r.value));
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Correct ${r.name}'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (r.sourceLine.isNotEmpty) ...[
            Text('Read from your report:', style: Theme.of(ctx).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text('"${r.sourceLine}"', style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Value', suffixText: r.unit),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.replaceAll(',', '.'))),
              child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    setState(() {
      _report = _report.copyWith(
          results: [for (final x in _report.results) x.key == r.key ? x.copyWith(value: v) : x]);
    });
  }

  void _remove(LabResult r) => setState(() {
        _report = _report.copyWith(results: _report.results.where((x) => x.key != r.key).toList());
      });

  Future<void> _aiSummary() async {
    final state = AppScope.read(context);
    if (!state.api.isConfigured) {
      _snack('Add a MediScan server in Settings to use the AI explanation.');
      return;
    }
    setState(() => _aiBusy = true);
    try {
      final (text, source) = await state.api.summarize(_report.results);
      setState(() {
        _report = _report.copyWith(aiSummary: text);
        _aiSource = source;
      });
    } catch (e) {
      _snack('AI explanation failed: $e');
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    final title = _title.text.trim().isEmpty ? 'Lab report' : _title.text.trim();
    await state.saveReport(_report.copyWith(title: title));
    if (!mounted) return;
    _snack(state.lastSyncError != null ? 'Saved on this device. Sync failed: ${state.lastSyncError}' : 'Report saved');
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: const Text('It will be removed from this device (and the server, if sync is on). This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.read(context).deleteReport(_report.id);
    if (mounted) Navigator.of(context).pop(false);
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final results = _report.results;

    // Abnormal values first within each body-system group.
    final groups = <String, List<LabResult>>{};
    for (final r in results) {
      groups.putIfAbsent(categoryOf(r.key), () => []).add(r);
    }
    for (final g in groups.values) {
      g.sort((a, b) => (b.isAbnormal ? 1 : 0).compareTo(a.isAbnormal ? 1 : 0));
    }
    final corrected = results.where((r) => r.decimalCorrected).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Your results' : _report.title),
        actions: [
          if (!widget.isNew)
            IconButton(tooltip: 'Delete report', onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.check_rounded),
        label: Text(widget.isNew ? 'Save report' : 'Save changes'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
        children: [
          Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Name + date
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _title,
                      style: tt.titleMedium,
                      decoration: const InputDecoration(
                        labelText: 'Report name',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(formatDate(_report.takenAt)),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              _Snapshot(results: results, summary: state.explainer.summarise(results), note: widget.note),
              if (corrected.isNotEmpty) ...[
                const SizedBox(height: 12),
                GlassCard(
                  color: statusStyle(context, ResultStatus.low).bg.withValues(alpha: 0.75),
                  padding: const EdgeInsets.all(14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.info_rounded, color: statusStyle(context, ResultStatus.low).fg),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'The scan missed some decimal points in ${corrected.map((r) => r.name).join(', ')}, '
                        'and MediScan restored them. Please check those values against your report.',
                        style: tt.bodyMedium,
                      ),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              _AiCard(
                summary: _report.aiSummary,
                source: _aiSource,
                busy: _aiBusy,
                enabled: results.isNotEmpty,
                onAsk: _aiSummary,
              ),
              for (final entry in groups.entries) ...[
                const SizedBox(height: 14),
                SectionTitle(entry.key,
                    trailing: Text('${entry.value.length} test${entry.value.length == 1 ? '' : 's'}',
                        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
                for (final r in entry.value) ...[
                  _ResultTile(
                    result: r,
                    explanation: state.explainer.explain(r),
                    onEdit: () => _editValue(r),
                    onRemove: () => _remove(r),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (_report.rawText.isNotEmpty) ...[
                const SizedBox(height: 6),
                GlassCard(
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      leading: const Icon(Icons.text_snippet_outlined),
                      title: const Text('Text read from the report'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [SelectableText(_report.rawText, style: tt.bodySmall)],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const DisclaimerNote(),
            ]),
          ),
        ],
      ),
    );
  }
}

/// At-a-glance counts plus the plain-language summary.
class _Snapshot extends StatelessWidget {
  final List<LabResult> results;
  final String summary;
  final String? note;
  const _Snapshot({required this.results, required this.summary, this.note});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final high = results.where((r) => r.status == ResultStatus.high).length;
    final low = results.where((r) => r.status == ResultStatus.low).length;
    final normal = results.length - high - low;

    Widget tile(ResultStatus s, int n, String label) {
      final st = statusStyle(context, s);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: st.bg.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text('$n', style: tt.headlineMedium?.copyWith(color: st.fg, height: 1.1)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: st.fg, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ]),
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBadge(Icons.monitor_heart_rounded),
          const SizedBox(width: 12),
          Expanded(child: Text('Health snapshot', style: tt.titleMedium)),
          Text('${results.length} tests', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          tile(ResultStatus.normal, normal, 'In range'),
          const SizedBox(width: 8),
          tile(ResultStatus.high, high, 'Above range'),
          const SizedBox(width: 8),
          tile(ResultStatus.low, low, 'Below range'),
        ]),
        const SizedBox(height: 14),
        Text(summary, style: tt.bodyMedium?.copyWith(height: 1.45)),
        if (note != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(Icons.bolt_rounded, size: 16, color: cs.primary),
            const SizedBox(width: 4),
            Expanded(child: Text(note!, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
          ]),
        ],
      ]),
    );
  }
}

class _AiCard extends StatelessWidget {
  final String? summary, source;
  final bool busy, enabled;
  final VoidCallback onAsk;
  const _AiCard({required this.summary, required this.source, required this.busy, required this.enabled, required this.onAsk});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    const violet = Color(0xFF7C3AED);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBadge(Icons.auto_awesome_rounded, color: violet),
          const SizedBox(width: 12),
          Expanded(child: Text('AI explanation', style: tt.titleMedium)),
          if (source != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: violet.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: Text(source == 'llm' ? 'AI model' : 'Rule-based',
                  style: const TextStyle(color: violet, fontSize: 11.5, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: 10),
        Text(
          summary ?? 'Get a friendly, plain-language overview of the whole report from the MediScan server.',
          style: tt.bodyMedium?.copyWith(height: 1.45, color: summary == null ? cs.onSurfaceVariant : null),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: busy || !enabled ? null : onAsk,
          icon: busy
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(summary == null ? Icons.chat_bubble_outline_rounded : Icons.refresh_rounded),
          label: Text(summary == null ? 'Explain my report' : 'Explain again'),
        ),
      ]),
    );
  }
}

class _ResultTile extends StatefulWidget {
  final LabResult result;
  final String explanation;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  const _ResultTile({required this.result, required this.explanation, required this.onEdit, required this.onRemove});

  @override
  State<_ResultTile> createState() => _ResultTileState();
}

class _ResultTileState extends State<_ResultTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final s = statusStyle(context, r.status);

    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.name, style: tt.titleSmall),
                  const SizedBox(height: 2),
                  Text('Normal ${r.rangeLabel}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: formatNumber(r.value), style: tt.headlineSmall?.copyWith(color: s.fg)),
                  TextSpan(text: ' ${r.unit}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ])),
                const SizedBox(height: 4),
                StatusChip(r.status),
              ]),
            ]),
            const SizedBox(height: 12),
            RangeBar(r),
            if (r.decimalCorrected)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  Icon(Icons.info_outline_rounded, size: 14, color: statusStyle(context, ResultStatus.low).fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('Decimal point restored. Please check against your report.',
                        style: tt.bodySmall?.copyWith(color: statusStyle(context, ResultStatus.low).fg)),
                  ),
                ]),
              ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(children: [
                  Text('What does this mean?',
                      style: tt.labelLarge?.copyWith(color: cs.primary, fontWeight: FontWeight.w600)),
                  Icon(Icons.expand_more_rounded, color: cs.primary, size: 20),
                ]),
              ),
              secondChild: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: s.bg.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
                  child: Text(widget.explanation, style: tt.bodyMedium?.copyWith(height: 1.45)),
                ),
                _AffectingMedicines(testKey: r.key),
                const SizedBox(height: 4),
                Wrap(spacing: 4, children: [
                  TextButton.icon(onPressed: widget.onEdit, icon: const Icon(Icons.edit_rounded, size: 16), label: const Text('Correct value')),
                  TextButton.icon(onPressed: widget.onRemove, icon: const Icon(Icons.close_rounded, size: 16), label: const Text('Remove')),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// "Medicines that can change this result", linking to the medicine guide.
class _AffectingMedicines extends StatelessWidget {
  final String testKey;
  const _AffectingMedicines({required this.testKey});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<(Medicine, String)>>(
      future: AppScope.read(context).medicines.affecting(testKey),
      builder: (context, snap) {
        final meds = snap.data ?? const [];
        if (meds.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Medicines that can change this result',
                style: tt.labelLarge?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (m, note) in meds.take(8))
                Tooltip(
                  message: note,
                  child: ActionChip(
                    avatar: const Icon(Icons.medication_rounded, size: 16),
                    label: Text(m.name),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => MedicineDetailScreen(medicine: m, name: m.name))),
                  ),
                ),
            ]),
          ]),
        );
      },
    );
  }
}
