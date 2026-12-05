import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/languages/packs.dart';

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  test('lists all string methods for Python 3.12', () {
    final methods = catalog.search(language: Language.python, type: 'str');
    expect(methods, hasLength(47));
    expect(methods.every((method) => method.type == 'str'), isTrue);
  });

  test('prioritizes exact and qualified matches', () {
    final methods = catalog.search(query: 'str.split()');
    expect(methods.first.id, 'py.str.split');
    expect(catalog.search(query: 'split').first.name, 'split');
    expect(
      catalog.search(query: 'String.split', language: Language.python),
      isEmpty,
    );
  });

  test('finds methods by their Russian description', () {
    final russian = LanguagePack.decode(
      AppLanguage.ru,
      File('localization/v1/ru.json').readAsStringSync(),
    );
    final methods = catalog
        .localized(russian.methods)
        .search(query: 'как разбить строку по пробелам');
    expect(methods.first.id, 'py.str.split');
    expect(methods.any((method) => method.language == Language.java), isTrue);
  });

  test('preserves Java overloads and their distinct anchors', () {
    final methods = catalog.search(
      query: 'String.split',
      language: Language.java,
      type: 'String',
    );
    final overloads = methods.where((method) => method.name == 'split');
    expect(overloads, hasLength(2));
    expect(overloads.map((method) => method.documentation.fragment).toSet(), {
      'split(java.lang.String)',
      'split(java.lang.String,int)',
    });
  });
}
