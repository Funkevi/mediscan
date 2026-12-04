import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';

/// Makes [AppState] available to the widget tree and rebuilds on changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState super.notifier, required super.child});

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// Colours for result status, readable in light and dark themes.
({Color bg, Color fg, String label, IconData icon}) statusStyle(BuildContext context, ResultStatus s) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  switch (s) {
    case ResultStatus.normal:
      return (
        bg: dark ? const Color(0xFF1E3B2A) : const Color(0xFFE3F4E8),
        fg: dark ? const Color(0xFF8FD9A8) : const Color(0xFF1B6B3A),
        label: 'Normal',
        icon: Icons.check_circle_outline,
      );
    case ResultStatus.high:
      return (
        bg: dark ? const Color(0xFF4A2120) : const Color(0xFFFDE7E5),
        fg: dark ? const Color(0xFFFFA9A0) : const Color(0xFFB3261E),
        label: 'High',
        icon: Icons.arrow_upward,
      );
    case ResultStatus.low:
      return (
        bg: dark ? const Color(0xFF4A3A12) : const Color(0xFFFFF1D6),
        fg: dark ? const Color(0xFFF5CD6B) : const Color(0xFF8A5A00),
        label: 'Low',
        icon: Icons.arrow_downward,
      );
  }
}

class StatusChip extends StatelessWidget {
  final ResultStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = statusStyle(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: 14, color: s.fg),
        const SizedBox(width: 4),
        Text(s.label, style: TextStyle(color: s.fg, fontWeight: FontWeight.w600, fontSize: 12)),
      ]),
    );
  }
}

/// Centres content and caps its width so desktop and web layouts stay readable.
class Constrained extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Constrained({super.key, required this.child, this.maxWidth = 760});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

const disclaimer =
    'MediScan is for education only and is not a medical device. It can misread reports. '
    'Always confirm values against the original report and talk to a qualified doctor.';
