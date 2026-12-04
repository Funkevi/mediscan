import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../widgets/app_scope.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key});

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  String? _key;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final keys = state.trackedKeys();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    if (keys.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trends')),
        body: const Center(child: Text('Save a few reports to see how your values change over time.')),
      );
    }
    final key = keys.contains(_key) ? _key! : keys.first;
    final analyte = state.refs.byKey(key)!;
    final series = state.series(key);

    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Constrained(
          maxWidth: 900,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in keys)
                ChoiceChip(
                  label: Text(state.refs.byKey(k)!.name),
                  selected: k == key,
                  onSelected: (_) => setState(() => _key = k),
                ),
            ]),
            const SizedBox(height: 20),
            Text('${analyte.name} (${analyte.unit})', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text(analyte.about, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 16),
            SizedBox(height: 280, child: _TrendChart(series: series, analyte: analyte)),
            const SizedBox(height: 8),
            Row(children: [
              Container(width: 14, height: 14, color: cs.primary.withValues(alpha: 0.12)),
              const SizedBox(width: 6),
              Text('Usual range', style: tt.bodySmall),
            ]),
            const SizedBox(height: 16),
            for (final (date, r) in series.reversed)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(formatDate(date)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('${formatNumber(r.value)} ${r.unit}  '),
                  StatusChip(r.status),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _TrendChart extends StatelessWidget {
  final List<(DateTime, LabResult)> series;
  final Analyte analyte;
  const _TrendChart({required this.series, required this.analyte});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final values = series.map((e) => e.$2.value).toList();
    // Shade the range from the latest report so the band matches the flags.
    final latest = series.last.$2;
    final rangeLow = latest.low ?? (latest.high == null ? analyte.low : null);
    final rangeHigh = latest.high ?? (latest.low == null ? analyte.high : null);
    final bounds = [...values, ?rangeLow, ?rangeHigh];
    var minY = bounds.reduce((a, b) => a < b ? a : b);
    var maxY = bounds.reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY).abs() * 0.15 + 1;
    minY = (minY - pad).clamp(0, double.infinity).toDouble();
    maxY += pad;

    final spots = [for (var i = 0; i < series.length; i++) FlSpot(i.toDouble(), series[i].$2.value)];
    final bandLow = rangeLow ?? minY;
    final bandHigh = rangeHigh ?? maxY;

    return LineChart(LineChartData(
      minY: minY,
      maxY: maxY,
      minX: -0.3,
      maxX: series.length - 0.7,
      gridData: FlGridData(
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => FlLine(color: cs.outlineVariant, strokeWidth: 0.5),
      ),
      borderData: FlBorderData(show: false),
      rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
        HorizontalRangeAnnotation(y1: bandLow, y2: bandHigh, color: cs.primary.withValues(alpha: 0.12)),
      ]),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 44,
            getTitlesWidget: (v, m) => v == m.min || v == m.max
                ? const SizedBox.shrink()
                : Text(formatNumber(v), style: const TextStyle(fontSize: 11)),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: 1,
            reservedSize: 28,
            getTitlesWidget: (v, m) {
              final i = v.round();
              if (i < 0 || i >= series.length || (v - i).abs() > 0.01) return const SizedBox.shrink();
              final d = series[i].$1;
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('${d.day}/${d.month}/${d.year % 100}', style: const TextStyle(fontSize: 11)),
              );
            },
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (spots) => [
            for (final s in spots)
              LineTooltipItem('${formatNumber(s.y)} ${analyte.unit}\n${formatDate(series[s.spotIndex].$1)}',
                  TextStyle(color: cs.onInverseSurface, fontSize: 12)),
          ],
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: cs.primary,
          barWidth: 2.5,
          dotData: FlDotData(
            getDotPainter: (spot, _, _, i) {
              final abnormal = series[i].$2.isAbnormal;
              return FlDotCirclePainter(
                radius: 5,
                color: abnormal ? cs.error : cs.primary,
                strokeWidth: 2,
                strokeColor: cs.surface,
              );
            },
          ),
        ),
      ],
    ));
  }
}
