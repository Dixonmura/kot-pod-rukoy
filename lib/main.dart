import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'native_docs.dart';
import 'reading_theme.dart';
import 'reference_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(App(catalog: Catalog.load(), openDocs: openDocumentation));
}

class App extends StatefulWidget {
  const App({super.key, required this.catalog, required this.openDocs});

  final Future<Catalog> catalog;
  final DocumentationOpener openDocs;

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  ReadingTheme readingTheme = ReadingTheme.day;

  @override
  Widget build(BuildContext context) {
    final palette = ReadingColors.of(readingTheme);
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
              readingTheme: readingTheme,
              onThemeChanged: (theme) => setState(() => readingTheme = theme),
              openDocs: widget.openDocs,
            );
          },
        ),
      ),
    );
  }
}
