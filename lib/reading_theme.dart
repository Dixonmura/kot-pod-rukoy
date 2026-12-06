import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

enum ReadingTheme {
  day('Day', Icons.light_mode_outlined),
  evening('Evening', Icons.brightness_6_outlined),
  night('Night', Icons.dark_mode_outlined);

  const ReadingTheme(this.label, this.icon);

  final String label;
  final IconData icon;
}

enum ReadingAccent {
  lavender('Lavender', Color(0xFFDCCCF3), Color(0xFF594184)),
  mint('Mint', Color(0xFFBAE8D5), Color(0xFF205946)),
  peach('Peach', Color(0xFFF7CEB8), Color(0xFF783C31)),
  blue('Blue', Color(0xFFC7DEFA), Color(0xFF294E7C));

  const ReadingAccent(this.label, this.swatch, this.dayInk);

  final String label;
  final Color swatch;
  final Color dayInk;
}

class ReadingColors {
  const ReadingColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.tint,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.baseBorder,
    required this.glow,
    required this.glowEnd,
    required this.codeInk,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color tint;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color baseBorder;
  final Color glow;
  final Color glowEnd;
  final Color codeInk;

  static ReadingColors of(
    ReadingTheme theme, [
    ReadingAccent accent = ReadingAccent.lavender,
  ]) {
    final base = _base(theme);
    if (accent == ReadingAccent.lavender) return base;
    final isDay = theme == ReadingTheme.day;
    final intensity = switch (theme) {
      ReadingTheme.day => .56,
      ReadingTheme.evening => .17,
      ReadingTheme.night => .09,
    };
    return ReadingColors(
      brightness: base.brightness,
      background: base.background,
      surface: base.surface,
      tint: Color.lerp(base.surface, accent.swatch, intensity)!,
      ink: base.ink,
      muted: base.muted,
      accent: isDay ? accent.dayInk : accent.swatch,
      baseBorder: Color.lerp(base.baseBorder, accent.swatch, intensity * .5)!,
      glow: Color.lerp(base.background, accent.swatch, intensity * 1.25)!,
      glowEnd: base.glowEnd,
      codeInk: base.codeInk,
    );
  }

  static ReadingColors _base(ReadingTheme theme) => switch (theme) {
    ReadingTheme.day => const ReadingColors(
      brightness: Brightness.light,
      background: Color(0xFFF7F6FB),
      surface: Color(0xFFFFFEFF),
      tint: Color(0xFFF0EBF8),
      ink: Color(0xFF28243A),
      muted: Color(0xFF59536C),
      accent: Color(0xFF594184),
      baseBorder: Color(0xFFE1DAEC),
      glow: Color(0xFFE9DFFC),
      glowEnd: Color(0xFFDFEEE9),
      codeInk: Color(0xFF246148),
    ),
    ReadingTheme.evening => const ReadingColors(
      brightness: Brightness.dark,
      background: Color(0xFF2D2938),
      surface: Color(0xFF393344),
      tint: Color(0xFF473B53),
      ink: Color(0xFFF8EFFB),
      muted: Color(0xFFD2C4DA),
      accent: Color(0xFFE6CFF8),
      baseBorder: Color(0xFF60516A),
      glow: Color(0xFF554056),
      glowEnd: Color(0xFF3B5255),
      codeInk: Color(0xFFBBE6CF),
    ),
    ReadingTheme.night => const ReadingColors(
      brightness: Brightness.dark,
      background: Color(0xFF141722),
      surface: Color(0xFF1D2230),
      tint: Color(0xFF262C40),
      ink: Color(0xFFF0F1FA),
      muted: Color(0xFFC0C5D9),
      accent: Color(0xFFCCC5FF),
      baseBorder: Color(0xFF384054),
      glow: Color(0xFF262B42),
      glowEnd: Color(0xFF202E36),
      codeInk: Color(0xFFA3D7C5),
    ),
  };

  Color get border => Color.lerp(baseBorder, accent, .09)!;

  Color get codeSurface => Color.lerp(surface, accent, .14)!;

  Color get codeBorder => Color.lerp(codeSurface, accent, .84)!;

  LinearGradient get gradient => LinearGradient(
    colors: [glow, tint, glowEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  ThemeData materialTheme() {
    final colors =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: accent,
          onPrimary: brightness == Brightness.light ? Colors.white : background,
          onSurface: ink,
          onSurfaceVariant: muted,
          surface: surface,
          surfaceContainer: tint,
          surfaceContainerHighest: codeSurface,
          secondaryContainer: tint,
          onSecondaryContainer: accent,
          outline: border,
          outlineVariant: border,
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      dividerColor: border,
      cardTheme: CardThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
      ),
      fontFamily: defaultTargetPlatform == TargetPlatform.windows
          ? 'Segoe UI'
          : null,
      visualDensity: VisualDensity.standard,
    );
  }

  TextStyle mono({double size = 14, Color? color, FontWeight? weight}) =>
      TextStyle(
        fontFamily: defaultTargetPlatform == TargetPlatform.windows
            ? 'Consolas'
            : 'monospace',
        color: color ?? ink,
        fontSize: size,
        fontWeight: weight,
        height: 1.35,
      );
}
