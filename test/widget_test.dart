import 'package:flutter_test/flutter_test.dart';
import 'package:kotpodrukoy/main.dart';

void main() {
  testWidgets('opens the application shell', (tester) async {
    await tester.pumpWidget(const App());
    expect(find.text('Кот под рукой · 0.1'), findsOneWidget);
  });
}
