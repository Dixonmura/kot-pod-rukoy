import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/reference_screen.dart';
import 'package:kotpodrukoy/studio_splash.dart';
import 'package:material_ui/material_ui.dart';

final _artwork = find.descendant(
  of: find.byType(StudioSplash),
  matching: find.byType(Image),
);

Future<void> _showArtworkFrame(WidgetTester tester) async {
  final image = tester.widget<Image>(_artwork);
  image.frameBuilder!(tester.element(_artwork), const SizedBox(), 0, false);
  tester.binding.scheduleFrame();
  await tester.pump();
  await tester.pump();
}

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  testWidgets(
    'a ready catalog waits for the first painted scene and the flash',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        App(
          catalog: Future.value(catalog),
          openDocs: (_) async => true,
          loadProfile: Future.value(LibraryProfile()),
        ),
      );
      await tester.pump();
      expect(find.byType(StudioSplash), findsOneWidget);
      expect(find.byType(ReferenceScreen), findsNothing);
      expect(
        tester.widget<Image>(_artwork).semanticLabel,
        'Кот под рукой · Dixon Studio',
      );
      final size = tester.getSize(_artwork);
      expect(size.width, 390);
      expect(size.width / size.height, closeTo(StudioSplash.aspectRatio, .001));

      await _showArtworkFrame(tester);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(StudioSplash), findsOneWidget);

      await tester.pump(
        StudioSplash.duration - const Duration(milliseconds: 580),
      );
      await tester.pump();
      expect(find.byType(StudioSplash), findsNothing);
      expect(find.byType(ReferenceScreen), findsOneWidget);
    },
  );

  testWidgets('the still stays while a slow catalog finishes loading', (
    tester,
  ) async {
    final loadingCatalog = Completer<Catalog>();
    await tester.pumpWidget(
      App(
        catalog: loadingCatalog.future,
        openDocs: (_) async => true,
        loadProfile: Future.value(LibraryProfile()),
      ),
    );
    await tester.pump();
    await _showArtworkFrame(tester);
    await tester.pump(StudioSplash.duration + const Duration(milliseconds: 25));
    await tester.pump();
    expect(find.byType(StudioSplash), findsOneWidget);
    expect(
      tester
          .widget<StudioSplash>(find.byType(StudioSplash))
          .onAnimationComplete,
      isNull,
    );

    loadingCatalog.complete(catalog);
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReferenceScreen), findsOneWidget);
  });

  testWidgets('system reduced motion presents just the still composition', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        loadProfile: Future.value(LibraryProfile()),
      ),
    );
    await tester.pump();
    await _showArtworkFrame(tester);
    expect(find.byType(StudioSplash), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StudioSplash),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
    );
    await tester.pump(
      StudioSplash.stillDuration + const Duration(milliseconds: 25),
    );
    await tester.pump();
    expect(find.byType(StudioSplash), findsNothing);
    expect(find.byType(ReferenceScreen), findsOneWidget);
  });
}
