import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/widgets/app_lock.dart';

void main() {
  // No native side here, so authentication fails: the gate must stay shut.
  testWidgets('a locked app stays hidden until authenticated', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => LockGate(locked: true, child: child!),
        home: const Text('rahasia'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('rahasia'), findsNothing);
    expect(find.text('MoneyTracker terkunci'), findsOneWidget);
  });
}
