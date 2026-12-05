import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/offline/library.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/reading_theme.dart';
import 'package:kotpodrukoy/search_layout.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  for (final layout in [SearchLayout.bottom, SearchLayout.onDemand]) {
    testWidgets('${layout.name} search expands and retains the filter', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 810));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        App(
          catalog: Future.value(catalog),
          openDocs: (_) async => true,
          initialProfile: LibraryProfile(searchLayout: layout),
        ),
      );
      await tester.pumpAndSettle();

      final search = find.byKey(const ValueKey('catalog-search'));
      final activate = find.byKey(const ValueKey('activate-catalog-search'));
      expect(search, findsNothing);
      await tester.tap(activate);
      await tester.pumpAndSettle();
      expect(search, findsOneWidget);
      await tester.enterText(search, 'str.strip');
      await tester.tap(find.byTooltip('Свернуть поиск'));
      await tester.pumpAndSettle();
      expect(search, findsNothing);
      expect(find.byKey(const ValueKey('open-py.str.strip')), findsOneWidget);
      await tester.tap(activate);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(search).controller?.text, 'str.strip');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(search, findsNothing);
    });
  }

  testWidgets('copy buttons provide code and readable favorites', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final messenger = tester.binding.defaultBinaryMessenger;
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        initialProfile: LibraryProfile(favorites: ['py.str.split']),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('open-py.str.split')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Копировать пример'));
    await tester.pumpAndSettle();
    final method = catalog['py.str.split']!;
    expect(copied, method.example);
    await tester.ensureVisible(find.byTooltip('Копировать результат'));
    await tester.tap(find.byTooltip('Копировать результат'));
    await tester.pumpAndSettle();
    expect(copied, method.output);
    await tester.ensureVisible(find.byTooltip('Копировать карточку'));
    await tester.tap(find.byTooltip('Копировать карточку'));
    await tester.pumpAndSettle();
    expect(copied, contains(method.documentation.toString()));
    expect(copied, contains(method.summary));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Избранное'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Копировать избранное'));
    await tester.pumpAndSettle();
    expect(copied, startsWith(method.signature));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byTooltip('Перенос между устройствами'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Копировать код переноса'));
    await tester.pumpAndSettle();
    expect(LibraryProfile.importFavorites(copied!, catalog), {'py.str.split'});
  });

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
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('open-py.str.split')),
        matching: find.text('str.split'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Карточка метода'), findsOneWidget);
    expect(opened, isEmpty);
    expect(find.text('Результат'), findsOneWidget);
    await tester.tap(find.text('Официальная документация'));
    expect(opened.single.fragment, 'str.split');
  });

  testWidgets(
    'method list keeps its position across navigation and scrolls back',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 660));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        App(catalog: Future.value(catalog), openDocs: (_) async => true),
      );
      await tester.pumpAndSettle();

      final list = find.byType(ListView);
      ScrollableState scroll() => tester.state(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      await tester.drag(list, const Offset(0, -430));
      await tester.pumpAndSettle();
      final position = scroll().position.pixels;
      expect(position, greaterThan(200));

      await tester.tap(find.text('Избранное'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Справочник'));
      await tester.pumpAndSettle();
      expect(scroll().position.pixels, closeTo(position, 1));
      await tester.drag(list, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(scroll().position.pixels, 0);
    },
  );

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

  testWidgets('Ctrl+K works before a click and exact submit opens the method', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      App(catalog: Future.value(catalog), openDocs: (_) async => true),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(
      tester
          .widget<EditableText>(find.byType(EditableText).first)
          .focusNode
          .hasFocus,
      isTrue,
    );

    await tester.enterText(
      find.byKey(const ValueKey('catalog-search')),
      'str.strip()',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('chars задаёт набор'), findsOneWidget);
  });

  testWidgets('navigation rail preserves a query across window sizes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 810));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      App(catalog: Future.value(catalog), openDocs: (_) async => true),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    final search = find.byKey(const ValueKey('catalog-search'));
    await tester.enterText(search, 'String.split');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Искать по всем языкам и классам'));
    await tester.pumpAndSettle();
    expect(find.text('String.split'), findsWidgets);

    await tester.binding.setSurfaceSize(const Size(820, 760));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.widget<TextField>(search).controller?.text, 'String.split');

    await tester.binding.setSurfaceSize(const Size(1280, 760));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.widget<TextField>(search).controller?.text, 'String.split');
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline catalogue opens the archive for the selected version', (
    tester,
  ) async {
    final links = <Uri>[];
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (uri) async {
          links.add(uri);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Офлайн'));
    await tester.pumpAndSettle();

    for (final language in Language.values) {
      final openArchive = find.byKey(ValueKey('archive-${language.name}'));
      await tester.ensureVisible(openArchive);
      await tester.tap(openArchive);
    }
    expect(links.map((uri) => uri.toString()), [
      'https://docs.python.org/3.12/download.html',
      'https://www.oracle.com/java/technologies/javase-jdk21-doc-downloads.html',
    ]);
  });

  testWidgets('settings applies a palette and links to the offline library', (
    tester,
  ) async {
    final saved = <LibraryProfile>[];
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        saveProfile: (value) async {
          saved.add(value);
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Вечерняя'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Мята'));
    await tester.pumpAndSettle();
    expect(saved.last.theme, ReadingTheme.evening);
    expect(saved.last.accent, ReadingAccent.mint);
    await tester.tap(find.text('Офлайн-библиотеки'));
    await tester.pumpAndSettle();
    expect(find.text('Офлайн-библиотеки'), findsOneWidget);
  });

  testWidgets('library shows required space and confirms before downloading', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('kot-library-ui-'),
    ))!;
    var requests = 0;
    final library = DocumentationLibrary(
      directory: () async => directory,
      downloads: Downloads(
        client: () {
          requests++;
          throw const DownloadError('Тестовый сервер недоступен.');
        },
      ),
    );
    addTearDown(() => directory.delete(recursive: true));
    await tester.runAsync(library.initialize);
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        library: library,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Офлайн'));
    await tester.pumpAndSettle();
    expect(find.text('Нужно ≈ 180 МиБ'), findsOneWidget);
    final download = find.byKey(const ValueKey('download-python'));
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(find.text('Скачать документацию Python 3.12?'), findsOneWidget);
    expect(find.textContaining('180 МиБ свободного места'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(requests, 0);
  });
}
