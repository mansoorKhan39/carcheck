import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';

/// Every colour of the app in one place. Light = soft cloud-white with calm teal. Dark = deep navy.
class Pal {
  const Pal({
    required this.paper,
    required this.surface,
    required this.soft,
    required this.text,
    required this.muted,
    required this.border,
    required this.shadow,
    required this.accent,
    required this.onAccent,
    required this.chili,
    required this.green,
    required this.blue,
    required this.orange,
    required this.mint,
    required this.peach,
    required this.sky,
    required this.butter,
    required this.lilac,
  });

  final Color paper; // page background
  final Color surface; // cards
  final Color soft; // quiet fills (disabled, tracks)
  final Color text;
  final Color muted;
  final Color border;
  final Color shadow; // the hard offset shadow
  final Color accent; // marigold, the main action colour
  final Color onAccent;
  final Color chili;
  final Color green;
  final Color blue;
  final Color orange;
  final Color mint;
  final Color peach;
  final Color sky;
  final Color butter;
  final Color lilac;

  static const Pal light = Pal(
    paper: Color(0xFFF5F7FB),
    surface: Color(0xFFFFFFFF),
    soft: Color(0xFFE9EEF6),
    text: Color(0xFF1F2A44),
    muted: Color(0xFF64708A),
    border: Color(0xFFE2E8F2),
    shadow: Color(0x1A2B3A67),
    accent: Color(0xFF0B8A7D),
    onAccent: Color(0xFFFFFFFF),
    chili: Color(0xFFE0485A),
    green: Color(0xFF23A26D),
    blue: Color(0xFF4F7CF0),
    orange: Color(0xFFF2994A),
    mint: Color(0xFFDDF5EC),
    peach: Color(0xFFFFE9DF),
    sky: Color(0xFFE3EDFF),
    butter: Color(0xFFFFF3CF),
    lilac: Color(0xFFEDE6FF),
  );

  static const Pal dark = Pal(
    paper: Color(0xFF111827),
    surface: Color(0xFF1B2436),
    soft: Color(0xFF263148),
    text: Color(0xFFEAF0FA),
    muted: Color(0xFF9AA8C2),
    border: Color(0xFF2C3850),
    shadow: Color(0x66000000),
    accent: Color(0xFF2CC4B2),
    onAccent: Color(0xFF08201D),
    chili: Color(0xFFFF7A87),
    green: Color(0xFF4CD68F),
    blue: Color(0xFF7FA2FF),
    orange: Color(0xFFFFB067),
    mint: Color(0xFF173A33),
    peach: Color(0xFF3A2A2B),
    sky: Color(0xFF1D2B4A),
    butter: Color(0xFF38331A),
    lilac: Color(0xFF2B2748),
  );

  static Pal of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

/// A colour mixed into a base, but fully opaque (so the hard shadow behind a card never shows through).
Color tint(Color color, Color base, [int alpha = 46]) => Color.alphaBlend(color.withAlpha(alpha), base);

class Breakpoints {
  static const double rail = 720; // from here on, a side rail instead of the bottom bar
  static const double extendedRail = 1100; // rail with labels
}

/// Side padding that grows with the screen.
double hPad(BuildContext context) => MediaQuery.sizeOf(context).width < 600 ? 16 : 28;

/// Big, heavy poster font for headings, numbers and stamps.
TextStyle displayStyle(double size, Color color, {double spacing = -0.3, double? height}) {
  if (kUseGoogleFonts) {
    return GoogleFonts.getFont(
      'Plus Jakarta Sans',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w800,
      letterSpacing: spacing,
      height: height,
    );
  }
  return TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w800, letterSpacing: spacing, height: height);
}

/// One look for every text field.
InputDecoration fieldDecoration(
  BuildContext context, {
  required String label,
  String? hint,
  String? helper,
}) {
  final p = Pal.of(context);
  OutlineInputBorder line(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    filled: true,
    fillColor: p.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    labelStyle: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
    border: line(p.border, 1.2),
    enabledBorder: line(p.border, 1.2),
    focusedBorder: line(p.accent, 1.8),
    errorBorder: line(p.chili, 1.2),
    focusedErrorBorder: line(p.chili, 1.8),
  );
}

TextStyle? _workSans(TextStyle? style) =>
    style == null ? null : GoogleFonts.getFont('Plus Jakarta Sans', textStyle: style);

class AppTheme {
  static ThemeData build(Brightness brightness) {
    final p = brightness == Brightness.dark ? Pal.dark : Pal.light;
    final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: brightness).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      surface: p.surface,
      onSurface: p.text,
      error: p.chili,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.paper,
    );
    var text = base.textTheme.apply(bodyColor: p.text, displayColor: p.text);
    if (kUseGoogleFonts) {
      // Only TextStyle is used here (not GoogleFonts.getTextTheme), so this works with every
      // google_fonts version, also the ones that bring their own TextTheme type.
      text = text.copyWith(
        displayLarge: _workSans(text.displayLarge),
        displayMedium: _workSans(text.displayMedium),
        displaySmall: _workSans(text.displaySmall),
        headlineLarge: _workSans(text.headlineLarge),
        headlineMedium: _workSans(text.headlineMedium),
        headlineSmall: _workSans(text.headlineSmall),
        titleLarge: _workSans(text.titleLarge),
        titleMedium: _workSans(text.titleMedium),
        titleSmall: _workSans(text.titleSmall),
        bodyLarge: _workSans(text.bodyLarge),
        bodyMedium: _workSans(text.bodyMedium),
        bodySmall: _workSans(text.bodySmall),
        labelLarge: _workSans(text.labelLarge),
        labelMedium: _workSans(text.labelMedium),
        labelSmall: _workSans(text.labelSmall),
      );
    }
    return base.copyWith(
      textTheme: text,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.text,
        contentTextStyle: TextStyle(color: p.paper, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
