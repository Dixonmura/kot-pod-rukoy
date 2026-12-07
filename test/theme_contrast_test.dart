import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/reading_theme.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return a >= b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
}

void main() {
  for (final theme in ReadingTheme.values) {
    for (final accent in ReadingAccent.values) {
      test('reading contrast in ${theme.name} with ${accent.name}', () {
        final palette = ReadingColors.of(theme, accent);
        final pairs = <(Color, Color)>[
          (palette.ink, palette.background),
          (palette.ink, palette.surface),
          (palette.ink, palette.tint),
          (palette.ink, palette.glow),
          (palette.ink, palette.glowEnd),
          (palette.muted, palette.background),
          (palette.muted, palette.surface),
          (palette.muted, palette.tint),
          (palette.accent, palette.surface),
          (palette.accent, palette.tint),
          (palette.accent, palette.glow),
          (palette.accent, palette.glowEnd),
          (palette.codeInk, palette.tint),
          (palette.codeInk, palette.codeSurface),
          (palette.ink, palette.codeSurface),
          (palette.accent, palette.codeSurface),
        ];
        expect(
          contrast(palette.codeBorder, palette.surface),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrast(palette.codeBorder, palette.codeSurface),
          greaterThanOrEqualTo(3),
        );
        for (final style in ReadingStyle.values) {
          final material = palette.materialTheme(style);
          final shape = material.cardTheme.shape! as RoundedRectangleBorder;
          expect(shape.borderRadius, style.panelCorners);
          expect(shape.side.width, style.frameWidth);
          for (final background in [
            palette.background,
            palette.surface,
            palette.tint,
          ]) {
            expect(
              contrast(shape.side.color, background),
              greaterThanOrEqualTo(3),
              reason: '${style.name}: ${shape.side.color} on $background',
            );
          }
          final appearance = material.extension<ReadingAppearance>()!;
          final codeBorder =
              appearance.codeBlock(palette.codeSurface).border! as Border;
          expect(
            contrast(codeBorder.top.color, palette.surface),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrast(codeBorder.top.color, palette.codeSurface),
            greaterThanOrEqualTo(3),
          );
          final button = material.filledButtonTheme.style!.shape!.resolve({})!;
          expect(button, style.controlShape);
          expect(
            contrast(
              material.colorScheme.onPrimary,
              material.colorScheme.primary,
            ),
            greaterThanOrEqualTo(4.5),
          );
        }
        for (final (ink, paper) in pairs) {
          expect(
            contrast(ink, paper),
            greaterThanOrEqualTo(4.5),
            reason: '$ink on $paper',
          );
        }
      });
    }
  }
}
