import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets('first wallet, record in three taps, then undo', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '100000');
    await tap(find.text('Mulai'));
    expect(find.text('Rp100.000'), findsWidgets);

    // zero amount must not save
    await tap(find.text('+ Catat'));
    await tap(find.text('Makan & Minum'));
    expect(find.text('Isi nominal dulu'), findsOneWidget);
    expect(await db.select(db.transactions).get(), isEmpty);

    await tap(find.byKey(const Key('key-2')));
    await tap(find.byKey(const Key('key-5')));
    await tap(find.byKey(const Key('key-000')));
    await tap(find.byKey(const Key('key-9')));
    await tap(find.byKey(const Key('key-'))); // delete the 9
    expect(find.text('Rp25.000'), findsOneWidget);
    await tap(find.text('Transportasi'));

    final saved = (await db.select(db.transactions).get()).single;
    expect((saved.type, saved.amount), ('expense', 25000));
    expect(find.text('Rp75.000'), findsWidgets);

    // the most used category now comes first
    expect(
      (await db.categoriesByUse('expense').get()).first.name,
      'Transportasi',
    );

    await tap(find.text('Urungkan'));
    expect(await db.select(db.transactions).get(), isEmpty);
    expect(find.text('Rp100.000'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await db.close();
  });
}
