import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/languages/packs.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/offline/library.dart';
import 'package:kotpodrukoy/offline/search.dart';
import 'package:kotpodrukoy/offline/sources.dart';
import 'package:kotpodrukoy/offline/storage.dart';
import 'package:kotpodrukoy/offline/translations.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

const _packs = 'localization/libraries/v1/ru';

void main() {
  test('published packs match the advertised topic count and size', () {
    for (final entry in russianReference.entries) {
      final source = entry.key;
      final pack = LibraryTranslation.decode(
        source,
        File('$_packs/${source.id}.json').readAsStringSync(),
      );
      expect(pack.topics.length, entry.value.topics);
      expect((pack.bytes / 1024).ceil(), entry.value.kib);
      expect(pack.topics[(source.defaultHome, '')], isNotNull);
      expect(
        () => LibraryTranslation.decode(
          source,
          '{"version":1,"language":"ru","library":"${source.id}",'
          '"pages":{"../index.html":{"title":"Example","markdown":"body","keywords":""}}}',
        ),
        throwsFormatException,
      );
    }
  });

  test('independent translations survive reopening and reject a broken replacement', () async {
    final root = await Directory.systemTemp.createTemp('kot-libraries-ru-');
    addTearDown(() => root.delete(recursive: true));
    final downloads = _Fixtures();
    final first = LibraryTranslations(
      supportDirectory: () async => root,
      downloads: downloads,
    );
    addTearDown(first.dispose);
    await first.download(gitDocs);
    await first.download(powerShellDocs);
    expect(first.installed.keys.toSet(), {'git', 'powershell'});
    downloads.rejectNext = true;
    await expectLater(first.download(gitDocs), throwsFormatException);

    final restored = LibraryTranslations(supportDirectory: () async => root);
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.installed.keys.toSet(), {'git', 'powershell'});
    final document = InstalledDocumentation(
      source: gitDocs,
      directory: root,
      home: 'index.html',
      format: DocumentationFormat.devDocsTar,
      bytes: 1,
    );
    final entries = {
      document: [
        DocumentationEntry(
          'git merge',
          'command',
          const DocumentationLocation('git-merge.html'),
        ),
      ],
    };
    expect(
      searchDocumentation(
        entries,
        'слияние ветки',
        keywords: {'git': restored.installed['git']!.keywords},
      ).single.entry.title,
      'git merge',
    );
    await restored.remove(gitDocs);
    expect(restored.installed.keys, ['powershell']);
    expect(
      File(p.join(root.path, 'library-translations-v1', 'ru', 'git.json'))
          .existsSync(),
      isFalse,
    );
  });

  testWidgets('Russian file can be downloaded and read with its original', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 810));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('kot-ru-reader-'),
    ))!;
    addTearDown(() => root.delete(recursive: true));
    final downloads = _Fixtures();
    final library = DocumentationLibrary(
      directory: () async => root,
      downloads: downloads,
    );
    final languages = LanguagePacks(
      supportDirectory: () async => root,
      downloads: downloads,
    );
    await tester.runAsync(() async {
      final directory = Directory(
        p.join(root.path, 'offline-docs', directoryKey('git')),
      );
      final article = documentationFile(directory, 'index.html');
      await article.parent.create(recursive: true);
      await article.writeAsString('<main><p>Original Git reference</p></main>');
      await File(p.join(directory.path, 'manifest.json')).writeAsString(
        jsonEncode({'home': 'index.html', 'format': 'devDocsTar', 'bytes': 42}),
      );
      await library.initialize();
      await library.translations.initialize();
      await languages.download(AppLanguage.ru);
    });
    await tester.pumpWidget(
      App(
        catalog: Future.value(
          Catalog.fromPacks(
            Language.values.map(
              (language) => File(language.asset).readAsStringSync(),
            ),
          ),
        ),
        openDocs: (_) async => true,
        library: library,
        languages: languages,
        initialProfile: LibraryProfile(
          interfaceLanguage: AppLanguage.ru,
          documentationLanguage: AppLanguage.ru,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gitTab = find.byKey(const ValueKey('reference-tab-git'));
    if (gitTab.evaluate().isNotEmpty) {
      await tester.tap(gitTab);
    } else {
      await tester.tap(find.byKey(const ValueKey('reference-tabs-more')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<DocumentationSource>, 'Git'),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Оглавление'), findsOneWidget);
    expect(
      find.text('Скачай русскую справку, чтобы открыть это оглавление.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Офлайн'));
    await tester.pumpAndSettle();
    final russian = find.byKey(const ValueKey('russian-reference-git'));
    await tester.ensureVisible(russian);
    await tester.tap(russian);
    await tester.pumpAndSettle();
    expect(find.text('Скачать русскую справку?'), findsOneWidget);
    await tester.tap(find.text('Скачать').last);
    await _waitFor(
      tester,
      () => library.translations.installed.containsKey('git'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Удалить русский · 13 КиБ'), findsOneWidget);

    final git = find.byKey(const ValueKey('open-library-git'));
    await Scrollable.ensureVisible(tester.element(git), alignment: .4);
    await tester.pumpAndSettle();
    expect(git.hitTestable(), findsOneWidget);
    await tester.tap(git);
    await _waitFor(tester, () => find.byType(HtmlWidget).evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.text('Русская справка'), findsOneWidget);
    expect(
      tester.widget<HtmlWidget>(find.byType(HtmlWidget)).html,
      contains('основные темы'),
    );

    await tester.tap(find.byKey(const ValueKey('toggle-reference-language')));
    await _waitFor(tester, () {
      final html = find.byType(HtmlWidget);
      return html.evaluate().isNotEmpty &&
          tester
              .widget<HtmlWidget>(html)
              .html
              .contains('Original Git reference');
    });
    expect(find.text('Английский оригинал'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Справочник'));
    await tester.pumpAndSettle();
    expect(find.text('Оглавление'), findsOneWidget);
    expect(
      tester.widget<HtmlWidget>(find.byType(HtmlWidget)).html,
      contains('git merge — объединить ветки'),
    );

    final search = find.byKey(const ValueKey('catalog-search'));
    await tester.enterText(search, 'слияние ветки');
    await tester.pumpAndSettle();
    expect(find.text('git merge — объединить ветки'), findsOneWidget);
    await tester.tap(find.byTooltip('Очистить поиск'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    final languagesLink = find.text('Языки');
    await tester.scrollUntilVisible(languagesLink, 120);
    await Scrollable.ensureVisible(
      tester.element(languagesLink),
      alignment: .45,
    );
    await tester.pumpAndSettle();
    expect(languagesLink.hitTestable(), findsOneWidget);
    await tester.tap(languagesLink);
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('documentation-language'));
    tester.widget<DropdownButton<AppLanguage>>(picker).onChanged!(
      AppLanguage.en,
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await _waitFor(tester, () {
      final html = find.byType(HtmlWidget);
      return html.evaluate().isNotEmpty &&
          tester
              .widget<HtmlWidget>(html)
              .html
              .contains('Original Git reference');
    });
    await tester.pumpAndSettle();
    expect(find.text('Table of contents'), findsOneWidget);
    expect(find.text('Оглавление'), findsNothing);
    expect(find.byTooltip('Настройки'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _waitFor(WidgetTester tester, bool Function() ready) async {
  for (var attempt = 0; attempt < 35 && !ready(); attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect(ready(), isTrue);
}

class _Fixtures extends Downloads {
  bool rejectNext = false;

  @override
  Future<String> text(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'text/plain',
  }) async {
    expect(allow(uri), isTrue);
    expect(allow(uri.replace(host: 'elsewhere.example')), isFalse);
    final filename = uri.pathSegments.last;
    if (uri.path.endsWith('/localization/v1/ru.json')) {
      return File('localization/v1/ru.json').readAsString();
    }
    expect(uri.path, contains('/localization/libraries/v1/ru/'));
    if (rejectNext) {
      rejectNext = false;
      return '{}';
    }
    return File('$_packs/$filename').readAsString();
  }
}
