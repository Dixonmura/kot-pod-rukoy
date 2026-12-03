import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

enum ReadingTheme {
  day('Дневная', Icons.light_mode_outlined),
  evening('Вечерняя', Icons.brightness_6_outlined),
  night('Ночная', Icons.dark_mode_outlined);

  const ReadingTheme(this.label, this.icon);

  final String label;
  final IconData icon;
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
    required this.border,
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
  final Color border;
  final Color glow;
  final Color glowEnd;
  final Color codeInk;

  static ReadingColors of(ReadingTheme theme) => switch (theme) {
    ReadingTheme.day => const ReadingColors(
      brightness: Brightness.light,
      background: Color(0xFFF7F6FB),
      surface: Color(0xFFFFFEFF),
      tint: Color(0xFFF0EBF8),
      ink: Color(0xFF28243A),
      muted: Color(0xFF59536C),
      accent: Color(0xFF594184),
      border: Color(0xFFE1DAEC),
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
      border: Color(0xFF60516A),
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
      border: Color(0xFF384054),
      glow: Color(0xFF262B42),
      glowEnd: Color(0xFF202E36),
      codeInk: Color(0xFFA3D7C5),
    ),
  };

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
          secondaryContainer: tint,
          onSecondaryContainer: accent,
          outline: border,
          outlineVariant: border,
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      dividerColor: border,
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
