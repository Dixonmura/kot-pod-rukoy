import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'about_screen.dart';
import 'catalog.dart';
import 'languages/localization.dart';
import 'languages/packs.dart';
import 'native_docs.dart';
import 'offline/library.dart';
import 'profile.dart';
import 'reading_theme.dart';
import 'reference_screen.dart';
import 'studio_splash.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  registerReferenceLicenses();
  final device = DeviceProfile();
  runApp(
    App(
      catalog: Catalog.load(),
      library: DocumentationLibrary(bundledAssets: rootBundle),
      languages: LanguagePacks(),
      openDocs: openDocumentation,
      loadProfile: device.read(),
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
    this.languages,
    this.initialProfile,
    this.loadProfile,
    this.saveProfile,
  });

  final Future<Catalog> catalog;
  final DocumentationOpener openDocs;
  final DocumentationLibrary? library;
  final LanguagePacks? languages;
  final LibraryProfile? initialProfile;
  final Future<LibraryProfile>? loadProfile;
  final Future<void> Function(LibraryProfile)? saveProfile;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final _profile = ProfileController(
    widget.initialProfile ?? LibraryProfile(),
    save: widget.saveProfile,
  );

  late final _readyCatalog = widget.loadProfile == null
      ? widget.catalog
      : _restoreStartupState();

  Future<Catalog> _restoreStartupState() async {
    // Let the catalog and saved settings load while the launch scene is visible.
    await Future.wait([
      widget.catalog,
      _restoreProfile(),
      if (widget.languages case final packs?) packs.initialize(),
    ]);
    return widget.catalog;
  }

  Future<void> _restoreProfile() async {
    try {
      final saved = await widget.loadProfile!;
      if (mounted) _profile.value = saved;
    } on Exception {
      // The default profile can still open the reference when storage fails.
    }
  }

  bool _introComplete = false;

  void _completeIntro() {
    if (mounted && !_introComplete) setState(() => _introComplete = true);
  }

  Catalog? _sourceCatalog;
  Catalog? _localizedCatalog;
  LanguagePack? _catalogLanguage;

  Catalog _present(Catalog original, LanguagePack? pack) {
    if (pack == null) return original;
    if (_sourceCatalog != original || _catalogLanguage != pack) {
      _sourceCatalog = original;
      _catalogLanguage = pack;
      _localizedCatalog = original.localized(pack.methods);
    }
    return _localizedCatalog!;
  }

  @override
  void initState() {
    super.initState();
    unawaited(widget.library?.initialize());
    unawaited(widget.library?.translations.initialize());
    unawaited(widget.languages?.initialize());
  }

  @override
  void dispose() {
    widget.library?.dispose();
    widget.languages?.dispose();
    _profile.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _profile,
      widget.languages,
      widget.library?.translations,
    ]),
    builder: (context, child) {
      final profile = _profile.value;
      final interface = widget.languages?[profile.interfaceLanguage];
      final documentation = widget.languages?[profile.documentationLanguage];
      final palette = ReadingColors.of(profile.theme, profile.accent);
      return MaterialApp(
        title: appDisplayName(interface?.language ?? AppLanguage.en),
        theme: palette.materialTheme(profile.style),
        debugShowCheckedModeBanner: false,
        locale: Locale(interface?.language.name ?? 'en'),
        supportedLocales: [
          for (final language in AppLanguage.values) Locale(language.name),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => KotLocalization(
          interface: interface,
          documentation: documentation,
          libraryTranslations:
              widget.library?.translations.installed ?? const {},
          child: child!,
        ),
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: palette.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: FutureBuilder<Catalog>(
            future: _readyCatalog,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Scaffold(
                  body: Center(
                    child: Text(context.tr('Could not open the reference')),
                  ),
                );
              }
              final catalog = snapshot.data;
              final isStartup = widget.loadProfile != null;
              final playIntro = isStartup && !_introComplete;
              if (isStartup && (playIntro || catalog == null)) {
                return StudioSplash(
                  onAnimationComplete: playIntro ? _completeIntro : null,
                );
              }
              if (catalog == null) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return ReferenceScreen(
                catalog: _present(catalog, documentation),
                profile: _profile,
                openDocs: widget.openDocs,
                library: widget.library,
                languages: widget.languages,
              );
            },
          ),
        ),
      );
    },
  );
}
