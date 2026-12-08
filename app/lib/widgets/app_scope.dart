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

/// The app-wide backdrop: deep ink (dark) or porcelain (light) with a soft
/// aurora of emerald, cyan and indigo light. Glass panes float above it.
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark
        ? const [Color(0xFF05080F), Color(0xFF0A1220), Color(0xFF0B0E1C)]
        : const [Color(0xFFF7F8FB), Color(0xFFF1F5F9), Color(0xFFF5F3FF)];
    final blobs = dark
        ? const [Color(0xFF0E9F8E), Color(0xFF0B7FA8), Color(0xFF4F46E5), Color(0xFF9333EA)]
        : const [Color(0xFF99F6E4), Color(0xFFBAE6FD), Color(0xFFC7D2FE), Color(0xFFF5D0FE)];
    final a = dark ? 0.28 : 0.65;

    Widget blob(Color c, double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [c.withValues(alpha: a), c.withValues(alpha: 0)]),
          ),
        );

    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: base),
        ),
      ),
      IgnorePointer(
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          final s = (w < h ? w : h);
          return ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 60, sigmaY: 60, tileMode: TileMode.decal),
            child: Stack(children: [
              Positioned(left: -s * 0.35, top: -s * 0.35, child: blob(blobs[0], s * 1.2)),
              Positioned(right: -s * 0.45, top: h * 0.08, child: blob(blobs[1], s * 1.0)),
              Positioned(left: -s * 0.2, bottom: -s * 0.4, child: blob(blobs[2], s * 1.1)),
              Positioned(right: -s * 0.25, bottom: h * 0.12, child: blob(blobs[3], s * 0.7)),
            ]),
          );
        }),
      ),
      child,
    ]);
  }
}

/// A frosted-glass panel: blurred backdrop, translucent fill, a hairline edge
/// that catches the light at the top, and a soft deep shadow.
/// Drop-in replacement for [Card].
class GlassCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final double blur;
  const GlassCard(
      {super.key, required this.child, this.color, this.gradient, this.radius = 24, this.padding, this.blur = 20});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(radius);
    final fill = color ?? (dark ? const Color(0xFF16213A).withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.72));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: (dark ? Colors.black : const Color(0xFF1E293B)).withValues(alpha: dark ? 0.35 : 0.06),
            blurRadius: 32,
            spreadRadius: -4,
            offset: const Offset(0, 14),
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
            decoration: BoxDecoration(borderRadius: r, color: gradient == null ? fill : null, gradient: gradient),
            child: CustomPaint(
              foregroundPainter: _EdgePainter(radius, dark),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [Colors.white.withValues(alpha: dark ? 0.05 : 0.4), Colors.white.withValues(alpha: 0)],
                  ),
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
      ),
    );
  }
}

/// Hairline border that is brighter at the top, like light on glass.
class _EdgePainter extends CustomPainter {
  final double radius;
  final bool dark;
  _EdgePainter(this.radius, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? [Colors.white.withValues(alpha: 0.18), Colors.white.withValues(alpha: 0.04)]
            : [Colors.white, Colors.white.withValues(alpha: 0.5)],
      ).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(radius)), paint);
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.dark != dark || old.radius != radius;
}

/// Frosted glass for bars. [floating] makes a rounded dock with margins.
class GlassBar extends StatelessWidget {
  final Widget child;
  final bool floating;
  const GlassBar({super.key, required this.child, this.floating = false});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (floating) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: GlassCard(
            radius: 30,
            blur: 28,
            color: dark ? const Color(0xFF111A2E).withValues(alpha: 0.78) : Colors.white.withValues(alpha: 0.82),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: child),
          ),
        ),
      );
    }
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dark ? Colors.white.withValues(alpha: 0.04) : Colors.white.withValues(alpha: 0.55),
            border: Border(
              right: BorderSide(color: Colors.white.withValues(alpha: dark ? 0.08 : 0.7), width: 0.8),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Fades and lifts its child into place, optionally after a short delay,
/// for a gentle staggered entrance.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int delayMs;
  const FadeSlideIn({super.key, required this.child, this.delayMs = 0});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(_curve),
          child: widget.child,
        ),
      );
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
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.08)],
        ),
        border: Border.all(color: c.withValues(alpha: 0.18)),
      ),
      child: Icon(icon, color: c, size: size * 0.5),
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
              width: 96,
              height: 96,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0E9F8E), Color(0xFF4F46E5)],
              )),
              child: Icon(icon, size: 42, color: Colors.white),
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

/// True on desktop and wide web windows, where screens use two columns.
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 1000;

/// Side-by-side panes on wide screens, stacked on phones.
class TwoPane extends StatelessWidget {
  final Widget left;
  final Widget? right;
  final int leftFlex, rightFlex;
  const TwoPane({super.key, required this.left, this.right, this.leftFlex = 1, this.rightFlex = 1});

  @override
  Widget build(BuildContext context) {
    final r = right;
    if (isWide(context) && r != null) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: leftFlex, child: left),
        const SizedBox(width: 28),
        Expanded(flex: rightFlex, child: r),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      left,
      if (r != null) ...[const SizedBox(height: 16), r],
    ]);
  }
}

/// Empty right-hand pane on wide screens, before there is a result.
class ResultPlaceholder extends StatelessWidget {
  final IconData icon;
  final String title, message;
  const ResultPlaceholder({super.key, required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 64),
      child: Column(children: [
        IconBadge(icon, size: 72),
        const SizedBox(height: 18),
        Text(title, style: tt.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(message, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant, height: 1.45), textAlign: TextAlign.center),
      ]),
    );
  }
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
