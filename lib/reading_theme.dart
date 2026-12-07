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
  blue('Sea Breeze', Color(0xFFC7DEFA), Color(0xFF294E7C));

  const ReadingAccent(this.label, this.swatch, this.dayInk);

  final String label;
  final Color swatch;
  final Color dayInk;
}

enum ReadingStyle {
  classic('Classic', Icons.view_agenda_outlined, 12, 9, 10, 1, 0, 40),
  soft('Soft', Icons.rounded_corner, 20, 22, 16, 1, 2, 44),
  outline('Outline', Icons.crop_square, 5, 4, 5, 1.6, 0, 40);

  const ReadingStyle(
    this.label,
    this.icon,
    this.panelRadius,
    this.controlRadius,
    this.codeRadius,
    this.frameWidth,
    this.elevation,
    this.buttonHeight,
  );

  final String label;
  final IconData icon;
  final double panelRadius;
  final double controlRadius;
  final double codeRadius;
  final double frameWidth;
  final double elevation;
  final double buttonHeight;

  BorderRadius get panelCorners => BorderRadius.circular(panelRadius);
  BorderRadius get controlCorners => BorderRadius.circular(controlRadius);
  BorderRadius get codeCorners => BorderRadius.circular(codeRadius);

  RoundedRectangleBorder get controlShape =>
      RoundedRectangleBorder(borderRadius: controlCorners);
}

class ReadingAppearance extends ThemeExtension<ReadingAppearance> {
  const ReadingAppearance(this.style, this.codeBorder);

  final ReadingStyle style;
  final Color codeBorder;

  static ReadingAppearance of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ReadingAppearance>() ??
        ReadingAppearance(ReadingStyle.classic, theme.colorScheme.outline);
  }

  BoxDecoration codeBlock(Color surface) => BoxDecoration(
    color: surface,
    borderRadius: style.codeCorners,
    border: Border.all(color: codeBorder, width: style.frameWidth + .2),
  );

  @override
  ReadingAppearance copyWith({ReadingStyle? style, Color? codeBorder}) =>
      ReadingAppearance(style ?? this.style, codeBorder ?? this.codeBorder);

  @override
  ReadingAppearance lerp(ReadingAppearance? other, double t) {
    if (other == null) return this;
    return ReadingAppearance(
      t < .5 ? style : other.style,
      Color.lerp(codeBorder, other.codeBorder, t)!,
    );
  }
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

  Color get panelBorder => Color.lerp(tint, accent, .72)!;

  Color get codeSurface => Color.lerp(surface, accent, .14)!;

  Color get codeBorder => Color.lerp(codeSurface, accent, .87)!;

  LinearGradient get gradient => LinearGradient(
    colors: [glow, tint, glowEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  ThemeData materialTheme([ReadingStyle style = ReadingStyle.classic]) {
    final frame = BorderSide(color: panelBorder, width: style.frameWidth);
    final panel = RoundedRectangleBorder(
      borderRadius: style.panelCorners,
      side: frame,
    );
    final button = ButtonStyle(
      shape: WidgetStatePropertyAll(style.controlShape),
      minimumSize: WidgetStatePropertyAll(Size(64, style.buttonHeight)),
    );
    final field = OutlineInputBorder(
      borderRadius: style.controlCorners,
      borderSide: frame,
    );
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
          outline: panelBorder,
          outlineVariant: border,
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      dividerColor: border,
      extensions: [ReadingAppearance(style, codeBorder)],
      cardTheme: CardThemeData(
        shape: panel,
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: style.elevation,
      ),
      dialogTheme: DialogThemeData(
        shape: panel,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: panel,
        color: surface,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      textButtonTheme: TextButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? frame.copyWith(color: border)
                : frame,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(style.controlShape)),
      ),
      chipTheme: ChipThemeData(shape: style.controlShape, side: frame),
      navigationBarTheme: NavigationBarThemeData(
        indicatorShape: style.controlShape,
      ),
      navigationRailTheme: NavigationRailThemeData(
        indicatorShape: style.controlShape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(
          borderSide: BorderSide(color: accent, width: style.frameWidth + .6),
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
