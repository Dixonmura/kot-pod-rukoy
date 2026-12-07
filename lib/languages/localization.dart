import 'package:material_ui/material_ui.dart';

import '../offline/search.dart';
import '../offline/sources.dart';
import '../offline/translations.dart';
import 'library_labels.dart';
import 'packs.dart';
import 'studio_labels.dart';

String appDisplayName(AppLanguage language) =>
    language == AppLanguage.ru ? 'Кот под рукой' : 'Code at Paw';

class KotLocalization extends InheritedWidget {
  const KotLocalization({
    super.key,
    required this.interface,
    required this.documentation,
    this.libraryTranslations = const {},
    required super.child,
  });

  final LanguagePack? interface;
  final LanguagePack? documentation;
  final Map<String, LibraryTranslation> libraryTranslations;

  @override
  bool updateShouldNotify(KotLocalization oldWidget) =>
      interface != oldWidget.interface ||
      documentation != oldWidget.documentation ||
      libraryTranslations != oldWidget.libraryTranslations;
}

final _placeholder = RegExp(r'\{([a-zA-Z0-9_]+)\}');

extension KotText on BuildContext {
  KotLocalization? get _localization =>
      dependOnInheritedWidgetOfExactType<KotLocalization>();

  String get displayName =>
      appDisplayName(_localization?.interface?.language ?? AppLanguage.en);

  AppLanguage get documentationLanguage =>
      _localization?.documentation?.language ?? AppLanguage.en;

  LibraryTranslation? translationFor(DocumentationSource source) =>
      documentationLanguage == AppLanguage.ru
      ? _localization?.libraryTranslations[source.id]
      : null;

  LibraryKeywords get documentationKeywords {
    final scope = _localization;
    if (scope?.documentation?.language != AppLanguage.ru) return const {};
    return {
      for (final entry in scope!.libraryTranslations.entries)
        entry.key: entry.value.keywords,
    };
  }

  TextDirection get documentationDirection => switch (documentationLanguage) {
    AppLanguage.ar || AppLanguage.ur => TextDirection.rtl,
    _ => TextDirection.ltr,
  };

  String tr(String source, [Map<String, Object> values = const {}]) =>
      _translate(source, _localization?.interface, values);

  String docTr(String source, [Map<String, Object> values = const {}]) =>
      _translate(source, _localization?.documentation, values);

  static String _translate(
    String source,
    LanguagePack? pack,
    Map<String, Object> values,
  ) {
    final text =
        pack?.interface[source] ??
        bundledLibraryLabels[pack?.language]?[source] ??
        studioLabels[pack?.language]?[source] ??
        source;
    if (values.isEmpty) return text;
    return text.replaceAllMapped(_placeholder, (match) {
      return values[match[1]]?.toString() ?? match[0]!;
    });
  }
}
