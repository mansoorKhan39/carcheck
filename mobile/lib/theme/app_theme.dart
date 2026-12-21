import 'package:flutter/material.dart';

/// Every colour of the app in one place. Dark = near-black with a lime accent (the main look). Light = paper and ink.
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
    paper: Color(0xFFF2F2EF),
    surface: Color(0xFFFFFFFF),
    soft: Color(0xFFE6E6E2),
    text: Color(0xFF111113),
    muted: Color(0xFF6B6B73),
    border: Color(0xFFE0E0DB),
    shadow: Color(0x14000000),
    accent: Color(0xFF111113),
    onAccent: Color(0xFFFFFFFF),
    chili: Color(0xFFD93B40),
    green: Color(0xFF1F9D57),
    blue: Color(0xFF3F6FE0),
    orange: Color(0xFFE88428),
    mint: Color(0xFFDDF3E6),
    peach: Color(0xFFFBE5DF),
    sky: Color(0xFFE2EAFB),
    butter: Color(0xFFF6F0CC),
    lilac: Color(0xFFECE6F8),
  );

  static const Pal dark = Pal(
    paper: Color(0xFF0D0D0F),
    surface: Color(0xFF1A1A1D),
    soft: Color(0xFF2A2A2E),
    text: Color(0xFFF4F4F5),
    muted: Color(0xFF9C9CA5),
    border: Color(0x24FFFFFF),
    shadow: Color(0x00000000),
    accent: Color(0xFFF4F4F5),
    onAccent: Color(0xFF0D0D0F),
    chili: Color(0xFFFF4D55),
    green: Color(0xFF7FD0FF),
    blue: Color(0xFF9DB6FF),
    orange: Color(0xFFFFA94D),
    mint: Color(0xFF121E27),
    peach: Color(0xFF2B1A1B),
    sky: Color(0xFF161E2C),
    butter: Color(0xFF2A2314),
    lilac: Color(0xFF211D2E),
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

/// Montserrat bold for headings and numbers. The font files are inside the app (assets/fonts), so no internet is needed.
TextStyle displayStyle(double size, Color color, {double spacing = -0.3, double? height}) => TextStyle(
      fontFamily: 'Montserrat',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w600,
      letterSpacing: spacing,
      height: height,
    );

/// One look for every text field.
InputDecoration fieldDecoration(
  BuildContext context, {
  required String label,
  String? hint,
  String? helper,
}) {
  final p = Pal.of(context);
  OutlineInputBorder line(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    filled: true,
    fillColor: const Color(0x14FFFFFF),
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    labelStyle: TextStyle(color: p.muted, fontWeight: FontWeight.w600),
    floatingLabelStyle: WidgetStateTextStyle.resolveWith(
      (states) => TextStyle(
        color: states.contains(WidgetState.focused) ? p.accent : p.muted,
        fontWeight: FontWeight.w700,
      ),
    ),
    hintStyle: TextStyle(color: p.muted.withAlpha(150), fontWeight: FontWeight.w500),
    border: line(p.muted.withAlpha(90), 1.4),
    enabledBorder: line(p.muted.withAlpha(90), 1.4),
    focusedBorder: line(p.accent, 2),
    errorBorder: line(p.chili, 1.2),
    focusedErrorBorder: line(p.chili, 1.8),
  );
}

/// New screens fade in while sliding in a little from the right.
class SoftPageTransitions extends PageTransitionsBuilder {
  const SoftPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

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
    final plain = base.textTheme.apply(fontFamily: 'Montserrat', bodyColor: p.text, displayColor: p.text);
    // text typed into fields: bigger, bolder, full white
    final text = plain.copyWith(
      bodyLarge: plain.bodyLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, color: p.text),
    );
    return base.copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SoftPageTransitions(),
          TargetPlatform.iOS: SoftPageTransitions(),
          TargetPlatform.windows: SoftPageTransitions(),
          TargetPlatform.linux: SoftPageTransitions(),
          TargetPlatform.macOS: SoftPageTransitions(),
        },
      ),
      textTheme: text,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.text,
        contentTextStyle: TextStyle(color: p.paper, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
