import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/medicine_service.dart';
import '../widgets/app_scope.dart';

/// Search the offline medicine guide, or the official US label database for
/// anything not in it.
class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  final _q = TextEditingController();
  List<Medicine>? _results;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_results == null) _search();
  }

  Future<void> _search() async {
    final r = await AppScope.read(context).medicines.search(_q.text);
    if (mounted) setState(() => _results = r);
  }

  void _open({Medicine? medicine, String? name}) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MedicineDetailScreen(medicine: medicine, name: name ?? medicine!.name)));

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final q = _q.text.trim();
    final results = _results;

    return Scaffold(
      appBar: AppBar(title: const Text('Medicines')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 120), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Look up what a medicine is for, how to take it, side effects and which lab results it can change.',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 14),
            GlassCard(
              radius: 18,
              child: TextField(
                controller: _q,
                onChanged: (_) => _search(),
                onSubmitted: (_) {
                  if (results != null && results.isNotEmpty) {
                    _open(medicine: results.first);
                  } else if (q.isNotEmpty) {
                    _open(name: q);
                  }
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search by name or brand, e.g. Dolo, metformin',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _q.clear();
                            _search();
                          }),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (results == null)
              const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            else ...[
              if (q.isNotEmpty)
                GlassCard(
                  child: ListTile(
                    leading: const IconBadge(Icons.public_rounded),
                    title: Text(results.isEmpty ? 'Not in the offline guide' : 'Search the official label'),
                    subtitle: Text('Look up "$q" in the US FDA drug label database (needs internet)'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(name: q),
                  ),
                ),
              if (q.isNotEmpty) const SizedBox(height: 14),
              SectionTitle(q.isEmpty ? 'Common medicines' : 'In the offline guide',
                  trailing: Text('${results.length}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant))),
              for (final m in results) ...[
                _MedicineTile(medicine: m, onTap: () => _open(medicine: m)),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 6),
            const DisclaimerNote(),
          ]),
        ),
      ]),
    );
  }
}

class _MedicineTile extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onTap;
  const _MedicineTile({required this.medicine, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final brands = medicine.aliases.take(3).join(', ');
    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const IconBadge(Icons.medication_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(medicine.name, style: tt.titleMedium),
                Text(medicine.drugClass, style: tt.bodySmall?.copyWith(color: cs.primary, fontWeight: FontWeight.w600)),
                if (brands.isNotEmpty)
                  Text('Also: $brands', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: cs.outline),
          ]),
        ),
      ),
    );
  }
}

/// Details for one medicine: the offline guide entry (when there is one) and
/// the official US label on request.
class MedicineDetailScreen extends StatefulWidget {
  final Medicine? medicine;
  final String name;
  const MedicineDetailScreen({super.key, this.medicine, required this.name});

  @override
  State<MedicineDetailScreen> createState() => _MedicineDetailScreenState();
}

class _MedicineDetailScreenState extends State<MedicineDetailScreen> {
  FdaLabel? _label;
  bool _loading = false;
  bool _searched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Nothing offline to show: go straight to the official label.
    if (widget.medicine == null) WidgetsBinding.instance.addPostFrameCallback((_) => _loadLabel());
  }

  Future<void> _loadLabel() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final m = widget.medicine;
      final l = await AppScope.read(context).medicines.fdaLabelAny([widget.name, if (m != null) ...m.aliases]);
      if (mounted) setState(() => _label = l);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not reach the FDA label service. Check your internet connection.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _searched = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.medicine;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final state = AppScope.of(context);
    final high = statusStyle(context, ResultStatus.high);

    Widget section(IconData icon, String title, Widget child, {Color? tint}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            color: tint,
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconBadge(icon, color: tint == null ? null : high.fg),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: tt.titleMedium)),
              ]),
              const SizedBox(height: 10),
              child,
            ]),
          ),
        );

    Widget bullets(List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7, right: 10),
                    child: Container(width: 6, height: 6, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
                  ),
                  Expanded(child: Text(i, style: tt.bodyMedium?.copyWith(height: 1.4))),
                ]),
              ),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: Text(m?.name ?? widget.name)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        Constrained(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (m != null) ...[
              GlassCard(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  const IconBadge(Icons.medication_rounded, size: 52),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name, style: tt.headlineSmall),
                      const SizedBox(height: 2),
                      Text(m.drugClass, style: tt.bodyMedium?.copyWith(color: cs.primary, fontWeight: FontWeight.w600)),
                      if (m.aliases.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Also known as ${m.aliases.join(', ')}',
                            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              section(Icons.healing_rounded, 'What it is used for', Text(m.uses, style: tt.bodyMedium?.copyWith(height: 1.45))),
              section(Icons.schedule_rounded, 'How it is usually taken',
                  Text(m.howToTake, style: tt.bodyMedium?.copyWith(height: 1.45))),
              section(Icons.sentiment_neutral_rounded, 'Common side effects', bullets(m.sideEffects)),
              section(Icons.emergency_rounded, 'Get medical help right away if', bullets(m.getHelp),
                  tint: high.bg.withValues(alpha: 0.75)),
              if (m.cautions.isNotEmpty) section(Icons.warning_amber_rounded, 'Good to know', bullets(m.cautions)),
              if (m.tests.isNotEmpty)
                section(
                  Icons.biotech_rounded,
                  'Lab results it can change',
                  bullets([for (final t in m.tests) '${state.refs.byKey(t.key)?.name ?? t.key}: ${t.note}']),
                ),
            ],
            _OfficialLabel(
              label: _label,
              loading: _loading,
              searched: _searched,
              error: _error,
              name: widget.name,
              onLoad: _loadLabel,
            ),
            const SizedBox(height: 16),
            const DisclaimerNote(),
          ]),
        ),
      ]),
    );
  }
}

class _OfficialLabel extends StatelessWidget {
  final FdaLabel? label;
  final bool loading, searched;
  final String? error;
  final String name;
  final VoidCallback onLoad;
  const _OfficialLabel(
      {required this.label, required this.loading, required this.searched, required this.error, required this.name, required this.onLoad});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final l = label;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const IconBadge(Icons.verified_outlined, color: Color(0xFF2563EB)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Official label', style: tt.titleMedium),
              Text('US FDA prescribing information via openFDA', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        if (loading)
          const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
        else if (error != null) ...[
          Text(error!, style: TextStyle(color: cs.error)),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton(onPressed: onLoad, child: const Text('Try again'))),
        ] else if (l == null && searched)
          Text('No US label found for "$name". Check the spelling, or try the generic name '
              '(for example "paracetamol" is "acetaminophen" in the US).')
        else if (l == null) ...[
          Text('Read the full official label: dosing, warnings, interactions and more. Only the medicine name is sent.',
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
                onPressed: onLoad, icon: const Icon(Icons.download_rounded), label: const Text('Load official label')),
          ),
        ] else ...[
          Text(l.genericName, style: tt.titleSmall),
          if (l.brandNames.isNotEmpty)
            Text('Brands: ${l.brandNames}', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 6),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Column(children: [
              for (final s in l.sections)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 12),
                  title: Text(s.title, style: tt.titleSmall),
                  children: [SelectableText(s.text, style: tt.bodyMedium?.copyWith(height: 1.45))],
                ),
            ]),
          ),
          Text('Labels are written for US healthcare professionals; ask a pharmacist if anything is unclear.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        ],
      ]),
    );
  }
}
