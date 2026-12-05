import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog.dart';
import 'reading_theme.dart';
import 'search_layout.dart';

class LibraryProfile {
  LibraryProfile({
    this.theme = ReadingTheme.day,
    this.accent = ReadingAccent.lavender,
    this.searchLayout = SearchLayout.standard,
    Iterable<String> favorites = const [],
  }) : favorites = Set.unmodifiable(favorites);

  final ReadingTheme theme;
  final ReadingAccent accent;
  final SearchLayout searchLayout;
  final Set<String> favorites;

  LibraryProfile copyWith({
    ReadingTheme? theme,
    ReadingAccent? accent,
    SearchLayout? searchLayout,
    Iterable<String>? favorites,
  }) => LibraryProfile(
    theme: theme ?? this.theme,
    accent: accent ?? this.accent,
    searchLayout: searchLayout ?? this.searchLayout,
    favorites: favorites ?? this.favorites,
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
          searchLayout:
              SearchLayout.values
                  .where((item) => item.name == data['searchLayout'])
                  .firstOrNull ??
              SearchLayout.standard,
          favorites: ids.whereType<String>(),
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
    'searchLayout': searchLayout.name,
    'favorites': favorites.toList()..sort(),
  });

  String exportFavorites() => jsonEncode({
    'format': 'kot-pod-rukoy-favorites',
    'version': 1,
    'ids': favorites.toList()..sort(),
  });

  static Set<String> importFavorites(String text, Catalog catalog) {
    if (text.length > 40000) {
      throw const FormatException('Код переноса слишком длинный.');
    }
    final Object? value;
    try {
      value = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Вставь код, скопированный из приложения.');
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
        'В справочнике отсутствуют карточки из кода.',
      );
    }
    throw const FormatException('Приложение не распознало формат переноса.');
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
      throw StateError('Не удалось сохранить настройки справочника.');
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

  Future<void> changeSearchLayout(SearchLayout layout) =>
      _change((profile) => profile.copyWith(searchLayout: layout));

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
