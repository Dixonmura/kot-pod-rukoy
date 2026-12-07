import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/languages/localization.dart';
import 'package:kotpodrukoy/languages/packs.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a saved blue accent is Sea Breeze even with an older pack', (
    tester,
  ) async {
    final oldRussian = LanguagePack.decode(AppLanguage.ru, '''
      {
        "schema": 1,
        "language": "ru",
        "interface": {"Blue": "Голубой"},
        "methods": {"py.str.strip": ["Кратко", "Подробно", ""]}
      }
    ''');
    final profile = ProfileController(
      LibraryProfile.fromStorage(
        '{"theme":"day","accent":"blue","favorites":[]}',
      ),
    );
    addTearDown(profile.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => KotLocalization(
          interface: oldRussian,
          documentation: null,
          child: child!,
        ),
        home: SettingsScreen(
          profile: profile,
          openLibrary: () {},
          libraryIdle: () => true,
        ),
      ),
    );
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Морской бриз'),
    );
    expect(chip.selected, isTrue);
    expect(profile.value.toStorage(), contains('"accent":"blue"'));
  });
}
