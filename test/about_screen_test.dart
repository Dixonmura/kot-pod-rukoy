import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/profile.dart';
import 'package:kotpodrukoy/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  testWidgets('settings opens studio, package and rights information', (
    tester,
  ) async {
    PackageInfo.setMockInitialValues(
      appName: 'Code at Paw',
      packageName: 'studio.dixon.kotpodrukoy.test',
      version: '0.1.7',
      buildNumber: '9',
      buildSignature: '',
    );
    final profile = ProfileController(LibraryProfile());
    addTearDown(profile.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          profile: profile,
          openLibrary: () {},
          libraryIdle: () => true,
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('About'), 300);
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.text('Code at Paw'), findsOneWidget);
    expect(find.text('Developed by Dixon Studio'), findsOneWidget);
    expect(find.text('Version 0.1.7 · build 9'), findsOneWidget);
    expect(find.text('Дмитрий Муравьёв'), findsOneWidget);
    expect(find.text('Third-party licenses'), findsOneWidget);
  });
}
