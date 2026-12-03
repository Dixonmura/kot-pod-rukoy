import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  testWidgets('mobile search and card stay available offline', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 810));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final opened = <Uri>[];
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('catalog-search'));
    await tester.enterText(search, 'str.split');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-py.str.split')));
    await tester.pumpAndSettle();
    expect(find.text('Карточка метода'), findsOneWidget);
    expect(find.text('Результат'), findsOneWidget);
    await tester.tap(find.text('Официальная документация'));
    expect(opened.single.fragment, 'str.split');
  });

  testWidgets('desktop keeps the list and selected overload together', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      App(catalog: Future.value(catalog), openDocs: (_) async => true),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Java 21'));
    await tester.enterText(
      find.byKey(const ValueKey('catalog-search')),
      'String.split',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('open-java.String.split(java.lang.String,int)'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('конечные пустые элементы сохраняются'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
