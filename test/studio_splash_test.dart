import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/languages/packs.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/reference_screen.dart';
import 'package:kotpodrukoy/studio_splash.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows studio branding while the catalog or profile is loading', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog = Completer<Catalog>();
    final profile = Completer<LibraryProfile>();
    await tester.pumpWidget(
      App(
        catalog: catalog.future,
        openDocs: (_) async => true,
        initialProfile: LibraryProfile(interfaceLanguage: AppLanguage.ru),
        loadProfile: profile.future,
      ),
    );

    expect(find.byType(StudioSplash), findsOneWidget);
    expect(find.text('Кот под рукой'), findsOneWidget);
    expect(find.text('by Dixon Studio'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.fitWidth);

    catalog.complete(
      Catalog([
        MethodCard.fromJson({
          'id': 'python.str.strip',
          'language': 'python',
          'type': 'str',
          'name': 'strip',
          'signature': 'str.strip(chars=None)',
          'summary': 'Trim the ends of a string.',
          'detail': 'Without chars, strip removes whitespace.',
          'example': "print(' hi '.strip())",
          'output': 'hi',
          'url': 'https://docs.python.org/3.12/library/stdtypes.html#str.strip',
        }),
      ]),
    );
    await tester.pump();
    expect(find.byType(StudioSplash), findsOneWidget);

    profile.complete(LibraryProfile());
    await tester.pump();
    await tester.pump();
    expect(find.byType(StudioSplash), findsNothing);
    expect(find.byType(ReferenceScreen), findsOneWidget);
  });
}
