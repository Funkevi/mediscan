import 'dart:ui' show ImageFilter;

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

// ---------------------------------------------------------------------------
// Glassmorphism
// ---------------------------------------------------------------------------

/// The app-wide backdrop: a soft gradient with large blurred colour blobs.
/// Glass cards are frosted panes on top of it.
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark
        ? const [Color(0xFF07131A), Color(0xFF0B1D26), Color(0xFF10172A)]
        : const [Color(0xFFE6F4F1), Color(0xFFEAF2FB), Color(0xFFF1ECFA)];
    final blobs = dark
        ? const [Color(0xFF0F766E), Color(0xFF1D4ED8), Color(0xFF7C3AED), Color(0xFF0E7490)]
        : const [Color(0xFF5EEAD4), Color(0xFF93C5FD), Color(0xFFC4B5FD), Color(0xFF67E8F9)];
    final a = dark ? 0.35 : 0.55;

    Widget blob(Color c, double size) => Container(
          width: size, height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: a)),
        );

    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: base),
        ),
      ),
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        final s = (w < h ? w : h);
        return ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 80, sigmaY: 80, tileMode: TileMode.decal),
          child: Stack(children: [
            Positioned(left: -s * 0.25, top: -s * 0.2, child: blob(blobs[0], s * 0.9)),
            Positioned(right: -s * 0.3, top: h * 0.18, child: blob(blobs[1], s * 0.8)),
            Positioned(left: w * 0.1, bottom: -s * 0.3, child: blob(blobs[2], s * 0.85)),
            Positioned(right: w * 0.05, bottom: h * 0.1, child: blob(blobs[3], s * 0.45)),
          ]),
        );
      }),
      child,
    ]);
  }
}

/// A frosted-glass panel: blurred backdrop, translucent fill, thin bright border.
/// Drop-in replacement for [Card].
class GlassCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final double blur;
  const GlassCard({super.key, required this.child, this.color, this.radius = 20, this.padding, this.blur = 18});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(radius);
    final fill = color ?? (dark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.55));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: (dark ? Colors.black : const Color(0xFF0F3D3A)).withValues(alpha: dark ? 0.30 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          // Fill (tint) and sheen are separate layers: a BoxDecoration ignores
          // `color` when a gradient is set.
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: r, color: fill),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white.withValues(alpha: dark ? 0.06 : 0.35),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.12 : 0.7), width: 1),
              ),
              // Material sits inside the decoration so ListTile/InkWell ink shows.
              child: Material(
                type: MaterialType.transparency,
                child: padding == null ? child : Padding(padding: padding!, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a bar (navigation bar / rail) in frosted glass.
class GlassBar extends StatelessWidget {
  final Widget child;
  const GlassBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.45),
            border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.08 : 0.6), width: 0.8),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Colours for result status, readable in light and dark themes.
({Color bg, Color fg, String label, IconData icon}) statusStyle(BuildContext context, ResultStatus s) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  switch (s) {
    case ResultStatus.normal:
      return (
        bg: dark ? const Color(0xFF173B29) : const Color(0xFFE2F5EA),
        fg: dark ? const Color(0xFF86DBA6) : const Color(0xFF16703B),
        label: 'Normal',
        icon: Icons.check_circle_rounded,
      );
    case ResultStatus.high:
      return (
        bg: dark ? const Color(0xFF4A1F1D) : const Color(0xFFFDE8E6),
        fg: dark ? const Color(0xFFFFA59B) : const Color(0xFFB42318),
        label: 'High',
        icon: Icons.arrow_upward_rounded,
      );
    case ResultStatus.low:
      return (
        bg: dark ? const Color(0xFF453610) : const Color(0xFFFFF2D6),
        fg: dark ? const Color(0xFFF4CC6A) : const Color(0xFF8F5B00),
        label: 'Low',
        icon: Icons.arrow_downward_rounded,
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: s.bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: 14, color: s.fg),
        const SizedBox(width: 4),
        Text(s.label, style: TextStyle(color: s.fg, fontWeight: FontWeight.w700, fontSize: 12)),
      ]),
    );
  }
}

/// A horizontal bar showing where a value sits relative to its normal range.
class RangeBar extends StatelessWidget {
  final LabResult result;
  const RangeBar(this.result, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = statusStyle(context, result.status);
    final normal = statusStyle(context, ResultStatus.normal);
    final lo = result.low, hi = result.high, v = result.value;

    double min, max, zoneStart, zoneEnd;
    if (lo != null && hi != null) {
      final span = (hi - lo).abs() == 0 ? hi.abs() + 1 : (hi - lo).abs();
      min = lo - span * 0.6;
      max = hi + span * 0.6;
      zoneStart = lo;
      zoneEnd = hi;
    } else if (hi != null) {
      min = 0;
      max = hi * 1.6;
      zoneStart = 0;
      zoneEnd = hi;
    } else if (lo != null) {
      min = 0;
      max = lo * 2.2;
      zoneStart = lo;
      zoneEnd = max;
    } else {
      return const SizedBox.shrink();
    }
    if (v < min) min = v - (max - min) * 0.05;
    if (v > max) max = v + (max - min) * 0.05;
    if (min < 0 && (lo ?? 0) >= 0 && v >= 0) min = 0;
    double frac(double x) => ((x - min) / (max - min)).clamp(0.0, 1.0);

    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      return SizedBox(
        height: 34,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0, right: 0, top: 9,
            child: Container(
              height: 8,
              decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
            ),
          ),
          Positioned(
            left: w * frac(zoneStart), width: w * (frac(zoneEnd) - frac(zoneStart)), top: 9,
            child: Container(
              height: 8,
              decoration: BoxDecoration(color: normal.fg.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(8)),
            ),
          ),
          Positioned(
            left: (w * frac(v) - 9).clamp(-2.0, w - 16), top: 4,
            child: Container(
              width: 18, height: 18,
              decoration: BoxDecoration(
                color: s.fg, shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).cardTheme.color ?? cs.surface, width: 3),
                boxShadow: [BoxShadow(color: s.fg.withValues(alpha: 0.35), blurRadius: 6)],
              ),
            ),
          ),
          if (lo != null)
            Positioned(
              left: (w * frac(lo) - 20).clamp(0.0, w - 40), top: 21, width: 40,
              child: Text(formatNumber(lo), textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
            ),
          if (hi != null)
            Positioned(
              left: (w * frac(hi) - 20).clamp(0.0, w - 40), top: 21, width: 40,
              child: Text(formatNumber(hi), textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
            ),
        ]),
      );
    });
  }
}

/// A small rounded icon tile used as a visual anchor on cards.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconBadge(this.icon, {super.key, this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: c, size: size * 0.52),
    );
  }
}

/// Section heading used inside pages.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          ?trailing,
        ]),
      );
}

/// Friendly empty state with an icon, title and message.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 88, height: 88,
              decoration: BoxDecoration(color: cs.primaryContainer.withValues(alpha: 0.6), shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: cs.primary),
            ),
            const SizedBox(height: 20),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ]),
        ),
      ),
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

class DisclaimerNote extends StatelessWidget {
  const DisclaimerNote({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.health_and_safety_outlined, size: 16, color: cs.outline),
      const SizedBox(width: 8),
      Expanded(
        child: Text(disclaimer, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.outline, height: 1.4)),
      ),
    ]);
  }
}

const disclaimer =
    'MediScan is for education only and is not a medical device. It can misread reports. '
    'Always confirm values against the original report and talk to a qualified doctor.';
