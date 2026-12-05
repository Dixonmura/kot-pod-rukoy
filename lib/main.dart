import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'native_docs.dart';
import 'offline/library.dart';
import 'profile.dart';
import 'reading_theme.dart';
import 'reference_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final device = DeviceProfile();
  LibraryProfile initialProfile;
  try {
    initialProfile = await device.read();
  } on Exception {
    initialProfile = LibraryProfile();
  }
  runApp(
    App(
      catalog: Catalog.load(),
      library: DocumentationLibrary(),
      openDocs: openDocumentation,
      initialProfile: initialProfile,
      saveProfile: device.write,
    ),
  );
}

class App extends StatefulWidget {
  const App({
    super.key,
    required this.catalog,
    required this.openDocs,
    this.library,
    this.initialProfile,
    this.saveProfile,
  });

  final Future<Catalog> catalog;
  final DocumentationOpener openDocs;
  final DocumentationLibrary? library;
  final LibraryProfile? initialProfile;
  final Future<void> Function(LibraryProfile)? saveProfile;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final _profile = ProfileController(
    widget.initialProfile ?? LibraryProfile(),
    save: widget.saveProfile,
  );

  @override
  void initState() {
    super.initState();
    unawaited(widget.library?.initialize());
  }

  @override
  void dispose() {
    widget.library?.dispose();
    _profile.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _profile,
    builder: (context, profile, child) {
      final palette = ReadingColors.of(profile.theme, profile.accent);
      return MaterialApp(
        title: 'Кот под рукой',
        theme: palette.materialTheme(),
        debugShowCheckedModeBanner: false,
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: palette.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: FutureBuilder<Catalog>(
            future: widget.catalog,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Scaffold(
                  body: Center(child: Text('Не удалось открыть справочник')),
                );
              }
              final catalog = snapshot.data;
              if (catalog == null) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return ReferenceScreen(
                catalog: catalog,
                profile: _profile,
                openDocs: widget.openDocs,
                library: widget.library,
              );
            },
          ),
        ),
      );
    },
  );
}
