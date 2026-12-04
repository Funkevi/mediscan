import 'package:flutter/material.dart';

import '../models/models.dart';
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
    );
    if (d != null) setState(() => _report = _report.copyWith(takenAt: d));
  }

  Future<void> _editValue(LabResult r) async {
    final ctrl = TextEditingController(text: formatNumber(r.value));
    final v = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Correct ${r.name}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: r.unit, helperText: 'From the report: "${r.sourceLine}"'),
        ),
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
      _snack('Set a server URL in Settings to use the AI summary.');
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
      _snack('AI summary failed: $e');
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _save() async {
    final state = AppScope.read(context);
    final title = _title.text.trim().isEmpty ? 'Lab report' : _title.text.trim();
    await state.saveReport(_report.copyWith(title: title));
    if (!mounted) return;
    if (state.lastSyncError != null) _snack('Saved on this device. Sync failed: ${state.lastSyncError}');
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: const Text('It will be removed from this device (and the server, if sync is on).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppScope.read(context).deleteReport(_report.id);
    if (mounted) Navigator.of(context).pop(false);
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final results = _report.results;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? 'Results' : _report.title),
        actions: [
          if (!widget.isNew)
            IconButton(tooltip: 'Delete', onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(widget.isNew ? 'Save report' : 'Save changes'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Constrained(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _title,
                    decoration: const InputDecoration(labelText: 'Report name', isDense: true),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event, size: 18),
                  label: Text(formatDate(_report.takenAt)),
                ),
              ]),
              const SizedBox(height: 16),
              Card(
                color: _report.abnormalCount > 0 ? cs.tertiaryContainer : cs.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Summary', style: tt.titleMedium),
                    const SizedBox(height: 6),
                    Text(state.explainer.summarise(results)),
                    if (widget.note != null) ...[
                      const SizedBox(height: 8),
                      Text(widget.note!, style: tt.bodySmall),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.auto_awesome, size: 20, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text('AI explanation', style: tt.titleMedium)),
                      if (_aiSource != null) Chip(label: Text(_aiSource == 'llm' ? 'LLM' : 'rules')),
                    ]),
                    const SizedBox(height: 8),
                    if (_report.aiSummary != null)
                      Text(_report.aiSummary!)
                    else
                      Text('Ask the MediScan server\'s language model for a friendly overview of this report.',
                          style: TextStyle(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _aiBusy || results.isEmpty ? null : _aiSummary,
                        icon: _aiBusy
                            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.chat_bubble_outline),
                        label: Text(_report.aiSummary == null ? 'Explain with AI' : 'Regenerate'),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Text('${results.length} values found', style: tt.titleSmall),
              const SizedBox(height: 8),
              for (final r in results) ...[
                _ResultTile(
                  result: r,
                  explanation: state.explainer.explain(r),
                  onEdit: () => _editValue(r),
                  onRemove: () => _remove(r),
                ),
                const SizedBox(height: 8),
              ],
              if (_report.rawText.isNotEmpty)
                ExpansionTile(
                  title: const Text('Text read from the report'),
                  tilePadding: EdgeInsets.zero,
                  children: [SelectableText(_report.rawText, style: tt.bodySmall)],
                ),
              const SizedBox(height: 8),
              Text(disclaimer, style: tt.bodySmall?.copyWith(color: cs.outline)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final LabResult result;
  final String explanation;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  const _ResultTile({required this.result, required this.explanation, required this.onEdit, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final s = statusStyle(context, result.status);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: s.fg, width: 4))),
        child: ExpansionTile(
          shape: const Border(),
          title: Row(children: [
            Expanded(child: Text(result.name, style: tt.titleSmall)),
            Text('${formatNumber(result.value)} ',
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: s.fg)),
            Text(result.unit, style: tt.bodySmall),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              StatusChip(result.status),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Range ${result.rangeLabel}${result.rangeFromReport ? ' (from report)' : ''}',
                  style: tt.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(explanation),
            Row(children: [
              TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit, size: 16), label: const Text('Correct value')),
              TextButton.icon(onPressed: onRemove, icon: const Icon(Icons.close, size: 16), label: const Text('Remove')),
            ]),
          ],
        ),
      ),
    );
  }
}
