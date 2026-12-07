import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'languages/packs.dart';
import 'reading_theme.dart';
import 'search_layout.dart';

const defaultHomeTabs = {'python', 'java', 'git', 'bash', 'powershell'};

class LibraryProfile {
  LibraryProfile({
    this.theme = ReadingTheme.day,
    this.accent = ReadingAccent.lavender,
    this.style = ReadingStyle.classic,
    this.searchLayout = SearchLayout.standard,
    this.interfaceLanguage = AppLanguage.en,
    this.documentationLanguage = AppLanguage.en,
    Iterable<String> favorites = const [],
    Iterable<String> homeTabs = defaultHomeTabs,
  }) : favorites = Set.unmodifiable(favorites),
       homeTabs = Set.unmodifiable(homeTabs);

  final ReadingTheme theme;
  final ReadingAccent accent;
  final ReadingStyle style;
  final SearchLayout searchLayout;
  final AppLanguage interfaceLanguage;
  final AppLanguage documentationLanguage;
  final Set<String> favorites;
  final Set<String> homeTabs;

  LibraryProfile copyWith({
    ReadingTheme? theme,
    ReadingAccent? accent,
    ReadingStyle? style,
    SearchLayout? searchLayout,
    AppLanguage? interfaceLanguage,
    AppLanguage? documentationLanguage,
    Iterable<String>? favorites,
    Iterable<String>? homeTabs,
  }) => LibraryProfile(
    theme: theme ?? this.theme,
    accent: accent ?? this.accent,
    style: style ?? this.style,
    searchLayout: searchLayout ?? this.searchLayout,
    interfaceLanguage: interfaceLanguage ?? this.interfaceLanguage,
    documentationLanguage: documentationLanguage ?? this.documentationLanguage,
    favorites: favorites ?? this.favorites,
    homeTabs: homeTabs ?? this.homeTabs,
  );

  static LibraryProfile fromStorage(String? text) {
    if (text == null) return LibraryProfile();
    try {
      final data = jsonDecode(text);
      if (data case {
        'theme': final String theme,
        'favorites': final List ids,
      }) {
        return LibraryProfile(
          theme:
              ReadingTheme.values
                  .where((item) => item.name == theme)
                  .firstOrNull ??
              ReadingTheme.day,
          accent:
              ReadingAccent.values
                  .where((item) => item.name == data['accent'])
                  .firstOrNull ??
              ReadingAccent.lavender,
          style:
              ReadingStyle.values
                  .where((item) => item.name == data['visualStyle'])
                  .firstOrNull ??
              ReadingStyle.classic,
          searchLayout:
              SearchLayout.values
                  .where((item) => item.name == data['searchLayout'])
                  .firstOrNull ??
              SearchLayout.standard,
          interfaceLanguage: AppLanguage.parse(data['interfaceLanguage']),
          documentationLanguage: AppLanguage.parse(
            data['documentationLanguage'],
          ),
          favorites: ids.whereType<String>(),
          homeTabs: switch (data['homeTabs']) {
            List values => values.whereType<String>(),
            _ => defaultHomeTabs,
          },
        );
      }
    } on FormatException {
      return LibraryProfile();
    }
    return LibraryProfile();
  }

  String toStorage() => jsonEncode({
    'theme': theme.name,
    'accent': accent.name,
    'visualStyle': style.name,
    'searchLayout': searchLayout.name,
    'interfaceLanguage': interfaceLanguage.name,
    'documentationLanguage': documentationLanguage.name,
    'favorites': favorites.toList()..sort(),
    'homeTabs': homeTabs.toList()..sort(),
  });

  String exportFavorites() => jsonEncode({
    'format': 'kot-pod-rukoy-favorites',
    'version': 1,
    'ids': favorites.toList()..sort(),
  });

  static Set<String> importFavorites(String text, Catalog catalog) {
    if (text.length > 40000) {
      throw const FormatException('The transfer code is too long.');
    }
    final Object? value;
    try {
      value = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Paste the code copied from the app.');
    }
    if (value case {
      'format': 'kot-pod-rukoy-favorites',
      'version': 1,
      'ids': final List ids,
    }) {
      final result = ids.whereType<String>().toSet();
      if (ids.every((id) => id is String) &&
          result.every((id) => catalog[id] != null)) {
        return result;
      }
      throw const FormatException(
        'Some cards from this code are missing from the reference.',
      );
    }
    throw const FormatException(
      'The app did not recognize the transfer format.',
    );
  }
}

class DeviceProfile {
  static const _key = 'library_profile_v1';

  Future<LibraryProfile> read() async {
    final preferences = await SharedPreferences.getInstance();
    return LibraryProfile.fromStorage(preferences.getString(_key));
  }

  Future<void> write(LibraryProfile profile) async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(_key, profile.toStorage())) {
      await preferences.reload();
      throw StateError('Could not save the reference settings.');
    }
  }
}

class ProfileController extends ValueNotifier<LibraryProfile> {
  ProfileController(super.value, {this.save});

  final Future<void> Function(LibraryProfile)? save;
  Future<void> _pending = Future.value();
  bool _disposed = false;

  Future<void> changeTheme(ReadingTheme theme) =>
      _change((profile) => profile.copyWith(theme: theme));

  Future<void> changeAccent(ReadingAccent accent) =>
      _change((profile) => profile.copyWith(accent: accent));

  Future<void> changeStyle(ReadingStyle style) =>
      _change((profile) => profile.copyWith(style: style));

  Future<void> changeSearchLayout(SearchLayout layout) =>
      _change((profile) => profile.copyWith(searchLayout: layout));

  Future<void> changeInterfaceLanguage(AppLanguage language) =>
      _change((profile) => profile.copyWith(interfaceLanguage: language));

  Future<void> changeDocumentationLanguage(AppLanguage language) =>
      _change((profile) => profile.copyWith(documentationLanguage: language));

  Future<void> useEnglishIfActive(AppLanguage language) => _change(
    (profile) => profile.copyWith(
      interfaceLanguage: profile.interfaceLanguage == language
          ? AppLanguage.en
          : null,
      documentationLanguage: profile.documentationLanguage == language
          ? AppLanguage.en
          : null,
    ),
  );

  Future<void> setHomeTab(String id, bool visible) => _change((profile) {
    final tabs = {...profile.homeTabs};
    if (visible) {
      tabs.add(id);
    } else {
      tabs.remove(id);
    }
    return profile.copyWith(homeTabs: tabs);
  });

  Future<void> toggleFavorite(String id) => _change((profile) {
    final favorites = {...profile.favorites};
    if (!favorites.remove(id)) favorites.add(id);
    return profile.copyWith(favorites: favorites);
  });

  Future<void> mergeFavorites(Set<String> ids) => _change(
    (profile) => profile.copyWith(favorites: {...profile.favorites, ...ids}),
  );

  Future<void> _change(LibraryProfile Function(LibraryProfile) modify) {
    final operation = _pending.then((_) async {
      final next = modify(value);
      await save?.call(next);
      if (!_disposed) value = next;
    });
    _pending = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
