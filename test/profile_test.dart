import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/catalog.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/reading_theme.dart';

void main() {
  final catalog = Catalog.fromPacks(
    Language.values.map((language) => File(language.asset).readAsStringSync()),
  );

  test(
    'existing profiles get default tabs and explicit hiding is saved',
    () async {
      final profile = ProfileController(
        LibraryProfile.fromStorage(
          '{"theme":"night","favorites":["py.str.split"]}',
        ),
      );
      addTearDown(profile.dispose);
      expect(profile.value.homeTabs, defaultHomeTabs);
      expect(profile.value.style, ReadingStyle.classic);
      await Future.wait([
        for (final id in defaultHomeTabs) profile.setHomeTab(id, false),
        profile.setHomeTab('javascript', true),
      ]);
      final restored = LibraryProfile.fromStorage(profile.value.toStorage());
      expect(restored.homeTabs, {'javascript'});
      expect(restored.favorites, {'py.str.split'});
      await profile.setHomeTab('javascript', false);
      expect(
        LibraryProfile.fromStorage(profile.value.toStorage()).homeTabs,
        isEmpty,
      );
    },
  );

  test('favorite code survives transfer between devices', () async {
    final sender = LibraryProfile(favorites: ['py.str.split', 'py.str.strip']);
    final receiver = ProfileController(
      LibraryProfile(favorites: ['py.str.strip', 'py.str.join']),
    );
    addTearDown(receiver.dispose);
    await receiver.mergeFavorites(
      LibraryProfile.importFavorites(sender.exportFavorites(), catalog),
    );
    expect(receiver.value.favorites, {
      'py.str.split',
      'py.str.strip',
      'py.str.join',
    });
  });

  test('invalid transfer stays separate from the saved profile', () {
    for (final code in [
      'example',
      '{"format":"kot-pod-rukoy-favorites","version":2,"ids":[]}',
      '{"format":"kot-pod-rukoy-favorites","version":1,"ids":["missing"]}',
    ]) {
      expect(
        () => LibraryProfile.importFavorites(code, catalog),
        throwsFormatException,
      );
    }
  });

  test('saves consecutive clicks without losing either change', () async {
    final written = <LibraryProfile>[];
    final controller = ProfileController(
      LibraryProfile(),
      save: (profile) async => written.add(profile),
    );
    addTearDown(controller.dispose);
    await Future.wait([
      controller.toggleFavorite('py.str.split'),
      controller.changeTheme(ReadingTheme.evening),
      controller.changeStyle(ReadingStyle.outline),
    ]);
    expect(written, hasLength(3));
    final restored = LibraryProfile.fromStorage(written.last.toStorage());
    expect(restored.favorites, {'py.str.split'});
    expect(restored.theme, ReadingTheme.evening);
    expect(restored.style, ReadingStyle.outline);
  });

  test(
    'failed save keeps the previous value and a later retry succeeds',
    () async {
      var fails = true;
      final controller = ProfileController(
        LibraryProfile(),
        save: (_) async {
          if (fails) throw StateError('disk error');
        },
      );
      addTearDown(controller.dispose);
      await expectLater(
        controller.toggleFavorite('py.str.split'),
        throwsStateError,
      );
      expect(controller.value.favorites, isEmpty);
      fails = false;
      await controller.toggleFavorite('py.str.split');
      expect(controller.value.favorites, {'py.str.split'});
    },
  );
}
