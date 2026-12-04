import 'package:flutter/material.dart';

import '../models/models.dart';
import '../widgets/app_scope.dart';
import 'result_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final reports = state.reports;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: reports.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.folder_open_outlined, size: 56, color: cs.outline),
                  const SizedBox(height: 12),
                  const Text('No saved reports yet. Scan one to start your history.', textAlign: TextAlign.center),
                ]),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: reports.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final r = reports[i];
                final abnormal = r.abnormalCount;
                return Constrained(
                  child: Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: abnormal > 0 ? cs.errorContainer : cs.primaryContainer,
                        child: Text('${r.results.length}',
                            style: TextStyle(color: abnormal > 0 ? cs.onErrorContainer : cs.onPrimaryContainer)),
                      ),
                      title: Text(r.title),
                      subtitle: Text(
                          '${formatDate(r.takenAt)} · ${abnormal == 0 ? 'all normal' : '$abnormal outside range'}'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => ResultScreen(report: r))),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
