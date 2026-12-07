import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/offline/library.dart';
import 'package:kotpodrukoy/offline/reader.dart';
import 'package:kotpodrukoy/offline/sources.dart';
import 'package:kotpodrukoy/offline/storage.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/reading_theme.dart';
import 'package:kotpodrukoy/search_layout.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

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
      await tester.tap(find.byTooltip('Collapse search'));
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
    await tester.tap(find.byTooltip('Copy example'));
    await tester.pumpAndSettle();
    final method = catalog['py.str.split']!;
    expect(copied, method.example);
    await tester.ensureVisible(find.byTooltip('Copy output'));
    await tester.tap(find.byTooltip('Copy output'));
    await tester.pumpAndSettle();
    expect(copied, method.output);
    await tester.ensureVisible(find.byTooltip('Copy method card'));
    await tester.tap(find.byTooltip('Copy method card'));
    await tester.pumpAndSettle();
    expect(copied, contains(method.documentation.toString()));
    expect(copied, contains(method.summary));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Copy favorites'));
    await tester.pumpAndSettle();
    expect(copied, startsWith(method.signature));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byTooltip('Transfer between devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy transfer code'));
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
    expect(find.text('Method details'), findsOneWidget);
    expect(opened, isEmpty);
    expect(find.text('Output'), findsOneWidget);
    await tester.tap(find.text('Official documentation'));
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

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reference'));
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
      find.textContaining('trailing empty elements are preserved'),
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
    expect(find.textContaining('chars is a set'), findsOneWidget);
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
    await tester.tap(find.text('Search all sources'));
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
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();

    for (final language in Language.values) {
      final openArchive = find.byKey(ValueKey('archive-${language.name}'));
      await tester.scrollUntilVisible(
        openArchive,
        120,
        scrollable: _libraryScroll,
        continuous: true,
      );
      await tester.pumpAndSettle();
      await tester.tap(openArchive);
      await tester.pumpAndSettle();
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
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evening'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mint'));
    await tester.pumpAndSettle();
    expect(saved.last.theme, ReadingTheme.evening);
    expect(saved.last.accent, ReadingAccent.mint);
    ThemeData materialTheme() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    final palette = materialTheme().colorScheme;
    await tester.ensureVisible(find.text('Soft'));
    await tester.tap(find.text('Soft'));
    await tester.pumpAndSettle();
    expect(saved.last.style, ReadingStyle.soft);
    final softPanel =
        materialTheme().cardTheme.shape! as RoundedRectangleBorder;
    await tester.tap(find.text('Outline'));
    await tester.pumpAndSettle();
    expect(saved.last.style, ReadingStyle.outline);
    expect(materialTheme().colorScheme, palette);
    final outlinePanel =
        materialTheme().cardTheme.shape! as RoundedRectangleBorder;
    expect(outlinePanel.borderRadius, isNot(softPanel.borderRadius));
    expect(outlinePanel.side.width, greaterThan(softPanel.side.width));
    await tester.scrollUntilVisible(find.text('Offline libraries'), 120);
    await tester.tap(find.text('Offline libraries'));
    await tester.pumpAndSettle();
    expect(find.text('Offline libraries'), findsOneWidget);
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
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    final download = find.byKey(const ValueKey('download-python'));
    await tester.scrollUntilVisible(download, 200, scrollable: _libraryScroll);
    expect(find.text('Needs ≈ 180 MiB'), findsOneWidget);
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(find.text('Download Python 3.12 documentation?'), findsOneWidget);
    expect(find.textContaining('180 MiB free'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(requests, 0);
  });

  testWidgets('six libraries share navigation on mobile and wide screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 810));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sources = [
      ...bundledDocumentationSources,
      ...documentationSources
          .where((source) => source.bundledAsset == null)
          .take(3),
    ];
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('kot-six-libraries-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    final library = DocumentationLibrary(directory: () async => root);
    await tester.runAsync(() async {
      for (final source in sources) {
        final target = Directory(
          p.join(root.path, 'offline-docs', directoryKey(source.id)),
        );
        final content = documentationFile(target, source.defaultHome);
        await content.parent.create(recursive: true);
        await content.writeAsString(
          source == gitDocs
              ? '<main><a href="git-merge">git-merge</a></main>'
              : '<main><p>${source.label} reference</p></main>',
        );
        await File(p.join(target.path, 'manifest.json')).writeAsString(
          jsonEncode({
            'home': source.defaultHome,
            'format': source.format.name,
            'bytes': 48,
          }),
        );
        if (source == gitDocs) {
          for (final entry in {
            'index.json': '{"entries":[{"name":"git-merge","path":"git-merge","type":"Commands"}]}',
            'git-merge.html': '<main><p>Git merge reference</p></main>',
          }.entries) {
            final file = documentationFile(target, entry.key);
            await file.parent.create(recursive: true);
            await file.writeAsString(entry.value);
          }
        }
      }
      await library.initialize();
    });
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        library: library,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Git and terminal'), findsOneWidget);

    await tester.tap(find.text('Search libraries'));
    await tester.pumpAndSettle();
    final picker = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    expect(picker.items!.map((item) => item.value), [
      '',
      ...sources.map((source) => source.id),
    ]);
    expect(find.text('All installed libraries'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    final sixth = find.byKey(ValueKey('open-library-${sources.last.id}'));
    await tester.scrollUntilVisible(sixth, 160, scrollable: _libraryScroll);
    await tester.pumpAndSettle();
    expect(sixth.hitTestable(), findsOneWidget);
    final position = tester
        .state<ScrollableState>(_libraryScroll)
        .position
        .pixels;
    expect(position, greaterThan(0));
    await tester.tap(sixth);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(DocumentationReader), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(_libraryScroll).position.pixels,
      closeTo(position, 1),
    );

    await tester.binding.setSurfaceSize(const Size(1280, 760));
    await tester.pumpAndSettle();
    expect(find.text('Select a library from the list'), findsOneWidget);
    await tester.scrollUntilVisible(sixth, 160, scrollable: _libraryScroll);
    await tester.pumpAndSettle();
    expect(sixth.hitTestable(), findsOneWidget);
    await tester.tap(sixth);
    await tester.pump();
    final reader = find.byWidgetPredicate(
      (widget) => widget is DocumentationReader && widget.onOpenPage == null,
    );
    expect(reader, findsOneWidget);
    expect(
      tester.widget<DocumentationReader>(reader).document.source,
      sources.last,
    );
    expect(
      tester.getRect(reader).left,
      greaterThanOrEqualTo(tester.getRect(_libraryList).right),
    );

    await tester.tap(find.text('Reference'));
    await tester.pumpAndSettle();
    final gitTab = find.byKey(const ValueKey('reference-tab-git'));
    await tester.tap(gitTab);
    await _waitForTopic(tester, 'git-merge');
    expect(find.text('Table of contents'), findsOneWidget);
    final chapter = tester.getRect(find.text('git-merge', findRichText: true));
    await tester.tapAt(chapter.centerLeft + const Offset(12, 0));
    await tester.pump();
    expect(tester.widget<DocumentationReader>(reader).document.source, gitDocs);
    expect(
      tester.widget<DocumentationReader>(reader).location.path,
      'git-merge.html',
    );

    await tester.tap(find.text('Offline'));
    await tester.pump();
    final showGit = find.byKey(const ValueKey('home-tab-git'));
    await tester.scrollUntilVisible(showGit, -160, scrollable: _libraryScroll);
    await Scrollable.ensureVisible(tester.element(showGit), alignment: .45);
    await tester.pumpAndSettle();
    expect(showGit.hitTestable(), findsOneWidget);
    await tester.tap(showGit);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reference'));
    await tester.pumpAndSettle();
    expect(gitTab, findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('catalog-search')),
      'merge',
    );
    await _waitForTopic(tester, 'git-merge');

    await tester.binding.setSurfaceSize(const Size(315, 810));
    await tester.pumpAndSettle();
    final more = find.byKey(const ValueKey('reference-tabs-more'));
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('PowerShell 7.6'), findsOneWidget);
    expect(find.text('Git'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

final _libraryList = find.byKey(const PageStorageKey('offline-library-list'));
final _libraryScroll = find.descendant(
  of: _libraryList,
  matching: find.byType(Scrollable),
);

Future<void> _waitForTopic(WidgetTester tester, String name) async {
  final topic = find.text(name, findRichText: true);
  for (var attempt = 0; attempt < 35 && topic.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 180));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect(topic, findsOneWidget);
}
