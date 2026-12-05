import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/widgets/entry_tile.dart';

void main() {
  testWidgets('month totals and categories, without transfers', (tester) async {
    tester.view.physicalSize = const Size(1080, 5000);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    Future<int> wallet(String name) => db
        .into(db.wallets)
        .insert(WalletsCompanion.insert(name: name, kind: 'bank'));
    final a = await wallet('A');
    final b = await wallet('B');
    final categories = await db.select(db.categories).get();
    final expense = categories.where((c) => c.type == 'expense').toList();
    final salary = categories.firstWhere((c) => c.type == 'income');
    final now = DateTime.now();
    Future<void> add(
      String type,
      int amount,
      DateTime day, {
      int? category,
      int? to,
    }) => db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: type,
            amount: amount,
            walletId: a,
            toWalletId: Value(to),
            categoryId: Value(category),
            date: isoDate(day),
          ),
        );
    final first = DateTime(now.year, now.month);
    // six categories: more than the donut has colors
    for (var i = 0; i < 6; i++) {
      await add('expense', (i + 1) * 1000, first, category: expense[i].id);
    }
    await add('income', 50000, first, category: salary.id);
    await add('transfer', 99999, first, to: b);
    // the last day of the previous month belongs to that month
    await add(
      'expense',
      7777,
      DateTime(now.year, now.month, 0),
      category: expense.first.id,
    );

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('+Rp50.000'), findsWidgets);
    expect(find.text('−Rp21.000'), findsOneWidget);
    expect(find.text('+Rp29.000'), findsOneWidget);
    for (var i = 1; i <= 6; i++) {
      expect(find.text('Rp$i.000'), findsOneWidget);
    }
    expect(find.text('29%'), findsOneWidget); // 6000 of 21000

    await tester.tap(find.byTooltip('Bulan sebelumnya').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('−Rp7.777'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await db.close();
  });
}
