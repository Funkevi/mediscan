import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'services/app_state.dart';
import 'widgets/app_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.create();
  runApp(MediScanApp(state: state));
}

const brandSeed = Color(0xFF0E9F8E); // emerald teal
const brandIndigo = Color(0xFF4F46E5);

/// The signature gradient used on hero cards and primary actions.
const brandGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF0E9F8E), Color(0xFF0B7FA8), Color(0xFF4F46E5)],
);

/// Plus Jakarta Sans is a variable font: map each style's weight onto the
/// font's `wght` axis so every weight renders correctly.
TextStyle? _jakarta(TextStyle? s, {FontWeight? weight, double? spacing}) {
  if (s == null) return null;
  final w = weight ?? s.fontWeight ?? FontWeight.w400;
  return s.copyWith(
    fontFamily: 'Jakarta',
    fontWeight: w,
    fontVariations: [FontVariation('wght', w.value.toDouble())],
    letterSpacing: spacing ?? s.letterSpacing,
  );
}

TextTheme _textTheme(TextTheme t) => t.copyWith(
      displaySmall: _jakarta(t.displaySmall, weight: FontWeight.w800, spacing: -1.0),
      headlineLarge: _jakarta(t.headlineLarge, weight: FontWeight.w800, spacing: -0.8),
      headlineMedium: _jakarta(t.headlineMedium, weight: FontWeight.w800, spacing: -0.6),
      headlineSmall: _jakarta(t.headlineSmall, weight: FontWeight.w700, spacing: -0.4),
      titleLarge: _jakarta(t.titleLarge, weight: FontWeight.w700, spacing: -0.2),
      titleMedium: _jakarta(t.titleMedium, weight: FontWeight.w700, spacing: -0.1),
      titleSmall: _jakarta(t.titleSmall, weight: FontWeight.w600),
      bodyLarge: _jakarta(t.bodyLarge),
      bodyMedium: _jakarta(t.bodyMedium),
      bodySmall: _jakarta(t.bodySmall),
      labelLarge: _jakarta(t.labelLarge, weight: FontWeight.w600),
      labelMedium: _jakarta(t.labelMedium, weight: FontWeight.w600),
      labelSmall: _jakarta(t.labelSmall, weight: FontWeight.w600, spacing: 0.6),
    );

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: brandSeed,
    brightness: brightness,
    surface: dark ? const Color(0xFF0A0F1A) : const Color(0xFFF7F8FB),
    primary: dark ? const Color(0xFF5EE0C8) : const Color(0xFF0A8A7B),
    secondary: dark ? const Color(0xFFA5B4FC) : brandIndigo,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness, fontFamily: 'Jakarta');
  final tt = _textTheme(base.textTheme);
  const pill = StadiumBorder();
  final btnText = _jakarta(const TextStyle(fontSize: 15), weight: FontWeight.w700);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: tt,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 17),
        shape: pill,
        textStyle: btnText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        shape: pill,
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: btnText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: pill, textStyle: btnText)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(textStyle: btnText, padding: const EdgeInsets.symmetric(vertical: 14)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      labelStyle: tt.labelLarge,
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.75),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.primary.withValues(alpha: dark ? 0.22 : 0.14),
      indicatorShape: const StadiumBorder(),
      surfaceTintColor: Colors.transparent,
      height: 66,
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
          )),
      labelTextStyle: WidgetStatePropertyAll(tt.labelMedium?.copyWith(color: scheme.primary)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: dark ? 0.22 : 0.14),
      indicatorShape: const StadiumBorder(),
      selectedIconTheme: IconThemeData(color: scheme.primary),
      selectedLabelTextStyle: tt.labelMedium?.copyWith(color: scheme.primary),
      unselectedLabelTextStyle: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xFF111827) : const Color(0xFFFCFCFE),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: tt.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentTextStyle: tt.bodyMedium?.copyWith(color: dark ? Colors.black : Colors.white),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.4)),
  );
}

class MediScanApp extends StatelessWidget {
  final AppState state;
  const MediScanApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'MediScan',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 300),
          builder: (context, child) => GlassBackground(child: child ?? const SizedBox()),
          home: const HomeShell(),
        ),
      ),
    );
  }
}
