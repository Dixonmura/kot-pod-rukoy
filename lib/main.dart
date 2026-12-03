import 'package:material_ui/material_ui.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'Кот под рукой',
    home: Scaffold(body: Center(child: Text('Кот под рукой · 0.1'))),
  );
}
