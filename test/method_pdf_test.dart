import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/method_pdf.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  testWidgets('can preview a method card or choose a subset of favorites', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 830));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        initialProfile: LibraryProfile(
          favorites: ['py.str.split', 'py.str.strip'],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-py.str.split')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Export PDF'));
    await tester.pumpAndSettle();

    expect(find.text('PDF preview'), findsOneWidget);
    expect(find.text('Save PDF'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();

    expect(find.text('Choose cards for the PDF'), findsOneWidget);
    final cards = find.byType(CheckboxListTile);
    expect(cards, findsNWidgets(2));
    await tester.tap(cards.first);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(cards.first).value, isFalse);
    await tester.tap(find.text('PDF preview'));
    await tester.pumpAndSettle();
    expect(find.text('Save PDF'), findsOneWidget);
  });

  testWidgets('a long localized paragraph flows across A4 pages', (
    tester,
  ) async {
    final normal = catalog['py.str.strip']!;
    final method = catalog.localized({
      normal.id: MethodText(
        'Удаляет пробелы по краям.',
        List.filled(45, 'Строка пояснения и точные границы метода.\n').join(),
        '',
      ),
    })[normal.id]!;
    final document = MethodPdf(
      [method, normal],
      title: 'Кот под рукой · Карточки методов',
      exampleLabel: 'Пример',
      outputLabel: 'Результат',
      documentationLabel: 'Официальная документация',
      documentationDirection: TextDirection.ltr,
    );
    addTearDown(document.dispose);

    expect(document.pageCount, greaterThan(1));
    final bytes = (await tester.runAsync(document.save))!;
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
