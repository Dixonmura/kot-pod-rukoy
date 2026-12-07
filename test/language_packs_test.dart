import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/downloads.dart';
import 'package:kotpodrukoy/languages/packs.dart';
import 'package:kotpodrukoy/main.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  test('all language packs match every built-in method card', () {
    for (final language in AppLanguage.values.skip(1)) {
      final pack = LanguagePack.decode(language, _fixture(language.name));
      expect(
        pack.methods.keys.toSet(),
        catalog.cards.map((card) => card.id).toSet(),
      );
      expect(pack.interface['Settings'], isNot('Settings'));
      final localized = catalog.localized(pack.methods);
      expect(
        localized['py.str.split']!.example,
        catalog['py.str.split']!.example,
      );
      expect(
        localized['py.str.split']!.summary,
        isNot(catalog['py.str.split']!.summary),
      );
    }
  });

  test('downloads and reopens two packs and frees the removed file', () async {
    final folder = await Directory.systemTemp.createTemp('kot-languages-test-');
    addTearDown(() => folder.delete(recursive: true));
    final library = LanguagePacks(
      supportDirectory: () async => folder,
      downloads: _FixtureLanguageDownloads(),
    );
    addTearDown(library.dispose);
    await library.download(AppLanguage.ru);
    await library.download(AppLanguage.es);
    expect(library.available, [AppLanguage.en, AppLanguage.ru, AppLanguage.es]);

    final reopened = LanguagePacks(supportDirectory: () async => folder);
    addTearDown(reopened.dispose);
    await reopened.initialize();
    expect(reopened[AppLanguage.ru]!.bytes, library[AppLanguage.ru]!.bytes);
    final selection = ProfileController(
      LibraryProfile(
        interfaceLanguage: AppLanguage.es,
        documentationLanguage: AppLanguage.ru,
      ),
    );
    addTearDown(selection.dispose);
    await selection.useEnglishIfActive(AppLanguage.ru);
    await reopened.remove(AppLanguage.ru);
    expect(reopened.available, [AppLanguage.en, AppLanguage.es]);
    expect(selection.value.interfaceLanguage, AppLanguage.es);
    expect(selection.value.documentationLanguage, AppLanguage.en);
    expect(
      File(p.join(folder.path, 'language-packs-v1', 'ru.json')).existsSync(),
      isFalse,
    );
    final saved = LibraryProfile.fromStorage(selection.value.toStorage());
    expect(saved.interfaceLanguage, AppLanguage.es);
    expect(saved.documentationLanguage, AppLanguage.en);
  });

  testWidgets('independent UI and documentation settings apply immediately', (
    tester,
  ) async {
    final folder = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('kot-languages-ui-'),
    ))!;
    addTearDown(() => folder.delete(recursive: true));
    final library = LanguagePacks(
      supportDirectory: () async => folder,
      downloads: _FixtureLanguageDownloads(),
    );
    await tester.runAsync(() async {
      await library.download(AppLanguage.ru);
      await library.download(AppLanguage.es);
    });
    final saved = <LibraryProfile>[];
    await tester.pumpWidget(
      App(
        catalog: Future.value(catalog),
        openDocs: (_) async => true,
        languages: library,
        initialProfile: LibraryProfile(
          interfaceLanguage: AppLanguage.es,
          documentationLanguage: AppLanguage.ru,
        ),
        saveProfile: (profile) async {
          saved.add(profile);
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ajustes'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'Code at Paw',
    );
    expect(find.text('Code at Paw'), findsOneWidget);
    expect(find.text('Разбить строку на части'), findsOneWidget);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    final languagesLink = find.text('Idiomas');
    await tester.scrollUntilVisible(languagesLink, 120);
    await Scrollable.ensureVisible(
      tester.element(languagesLink),
      alignment: .45,
    );
    await tester.pumpAndSettle();
    expect(languagesLink.hitTestable(), findsOneWidget);
    await tester.tap(languagesLink);
    await tester.pumpAndSettle();

    final menu = find.byKey(const ValueKey('interface-language'));
    expect(
      tester.widget<DropdownButton<AppLanguage>>(menu).value,
      AppLanguage.es,
    );
    tester.widget<DropdownButton<AppLanguage>>(menu).onChanged!(AppLanguage.ru);
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'Кот под рукой',
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Кот под рукой'), findsOneWidget);
    expect(saved.last.documentationLanguage, AppLanguage.ru);
  });
}

String _fixture(String code) =>
    File('localization/v1/$code.json').readAsStringSync();

class _FixtureLanguageDownloads extends Downloads {
  @override
  Future<String> text(
    Uri uri, {
    required bool Function(Uri) allow,
    int limit = 4 * mib,
    String accept = 'text/plain',
  }) async {
    expect(allow(uri), isTrue);
    expect(allow(uri.replace(host: 'elsewhere.example')), isFalse);
    return _fixture(uri.pathSegments.last.replaceAll('.json', ''));
  }
}
