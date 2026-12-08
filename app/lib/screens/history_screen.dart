import 'package:flutter/material.dart';

import '../models/models.dart';
import '../widgets/app_scope.dart';
import 'result_screen.dart';

class HistoryScreen extends StatelessWidget {
  final VoidCallback onScan;
  const HistoryScreen({super.key, required this.onScan});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final reports = state.reports;

    return Scaffold(
      appBar: AppBar(title: const Text('My reports')),
      body: reports.isEmpty
          ? EmptyState(
              icon: Icons.folder_open_rounded,
              title: 'No reports yet',
              message: 'Upload your first lab report and it will be saved here, on this device.',
              action: FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Upload a report'),
              ),
            )
          : isWide(context)
          ? ListView(
              padding: const EdgeInsets.fromLTRB(40, 8, 40, 40),
              children: [
                Constrained(
                  maxWidth: 1240,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 12),
                        child: Text(
                          '${reports.length} saved report${reports.length == 1 ? '' : 's'}',
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ),
                      LayoutBuilder(
                        builder: (context, c) {
                          final cols = c.maxWidth > 1100 ? 3 : 2;
                          final w = (c.maxWidth - (cols - 1) * 14) / cols;
                          return Wrap(
                            spacing: 14,
                            runSpacing: 14,
                            children: [
                              for (final r in reports)
                                SizedBox(
                                  width: w,
                                  child: _ReportCard(report: r),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
              itemCount: reports.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Constrained(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 2),
                      child: Text(
                        '${reports.length} saved report${reports.length == 1 ? '' : 's'}',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ),
                  );
                }
                return Constrained(child: _ReportCard(report: reports[i - 1]));
              },
            ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Report report;
  const _ReportCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    final high = report.results.where((r) => r.status == ResultStatus.high).length;
    final low = report.results.where((r) => r.status == ResultStatus.low).length;
    final normal = report.results.length - high - low;

    Widget pill(ResultStatus s, int n, String label) {
      final st = statusStyle(context, s);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: st.bg, borderRadius: BorderRadius.circular(20)),
        child: Text(
          '$n $label',
          style: TextStyle(color: st.fg, fontSize: 12, fontWeight: FontWeight.w700),
        ),
      );
    }

    return GlassCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: report))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 56,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      '${report.takenAt.day}',
                      style: tt.titleLarge?.copyWith(color: cs.onPrimaryContainer, height: 1.1),
                    ),
                    Text(
                      months[report.takenAt.month - 1],
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.onPrimaryContainer),
                    ),
                    Text(
                      '${report.takenAt.year}',
                      style: TextStyle(fontSize: 10, color: cs.onPrimaryContainer.withValues(alpha: 0.8)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(report.title, style: tt.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${report.results.length} tests', style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (normal > 0) pill(ResultStatus.normal, normal, 'normal'),
                        if (high > 0) pill(ResultStatus.high, high, 'high'),
                        if (low > 0) pill(ResultStatus.low, low, 'low'),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.outline),
            ],
          ),
        ),
      ),
    );
  }
}
