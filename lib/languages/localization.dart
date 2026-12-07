import 'package:material_ui/material_ui.dart';

import 'library_labels.dart';
import 'packs.dart';

String appDisplayName(AppLanguage language) =>
    language == AppLanguage.ru ? 'Кот под рукой' : 'Code at Paw';

class KotLocalization extends InheritedWidget {
  const KotLocalization({
    super.key,
    required this.interface,
    required this.documentation,
    required super.child,
  });

  final LanguagePack? interface;
  final LanguagePack? documentation;

  @override
  bool updateShouldNotify(KotLocalization oldWidget) =>
      interface != oldWidget.interface ||
      documentation != oldWidget.documentation;
}

final _placeholder = RegExp(r'\{([a-zA-Z0-9_]+)\}');

extension KotText on BuildContext {
  KotLocalization? get _localization =>
      dependOnInheritedWidgetOfExactType<KotLocalization>();

  String get displayName =>
      appDisplayName(_localization?.interface?.language ?? AppLanguage.en);

  AppLanguage get documentationLanguage =>
      _localization?.documentation?.language ?? AppLanguage.en;

  TextDirection get documentationDirection => switch (documentationLanguage) {
    AppLanguage.ar || AppLanguage.ur => TextDirection.rtl,
    _ => TextDirection.ltr,
  };

  String tr(String source, [Map<String, Object> values = const {}]) {
    final pack = _localization?.interface;
    final text =
        pack?.interface[source] ??
        bundledLibraryLabels[pack?.language]?[source] ??
        source;
    if (values.isEmpty) return text;
    return text.replaceAllMapped(_placeholder, (match) {
      return values[match[1]]?.toString() ?? match[0]!;
    });
  }
}
