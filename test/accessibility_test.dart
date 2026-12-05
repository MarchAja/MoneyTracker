import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/widgets/entry_tile.dart';

void main() {
  // every main screen, at normal and at double text size
  for (final scale in [1.0, 2.0]) {
    testWidgets('screens are accessible at text scale $scale', (tester) async {
      // 360 x 800 dp, a small phone
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final semantics = tester.ensureSemantics();
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      for (final name in ['Tunai', 'Rekening tabungan bersama']) {
        await db
            .into(db.wallets)
            .insert(WalletsCompanion.insert(name: name, kind: 'bank'));
      }
      await db
          .into(db.transactions)
          .insert(
            TransactionsCompanion.insert(
              type: 'expense',
              amount: 999999999999,
              walletId: 2,
              categoryId: const Value(5),
              date: isoDate(DateTime.now()),
            ),
          );

      final problems = <String>[];
      Future<void> check(String screen) async {
        await tester.pumpAndSettle();
        // layout overflows
        for (Object? e; (e = tester.takeException()) != null;) {
          problems.add('$screen: ${'$e'.split('\n').first}');
        }
        for (final guideline in [
          androidTapTargetGuideline,
          labeledTapTargetGuideline,
          textContrastGuideline,
        ]) {
          final result = await guideline.evaluate(tester);
          if (!result.passed) problems.add('$screen: ${result.reason}');
        }
      }

      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Finder tab(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

      await tester.pumpWidget(MoneyTrackerApp(db: db));
      await tester.pumpAndSettle();
      // scroll to the end: the contrast check misreads text cut by the edge
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await check('Beranda');
      await tap(find.text('+ Catat'));
      await check('Catat');
      await tester.ensureVisible(find.byTooltip('Tutup'));
      await tap(find.byTooltip('Tutup'));
      await tester.ensureVisible(find.text('Patungan & split bill'));
      await tap(find.text('Patungan & split bill'));
      await check('Daftar patungan');
      await tap(find.text('+ Buat'));
      await check('Buat patungan');
      await tap(find.byType(BackButton));
      await tap(find.byType(BackButton));
      for (final name in ['Riwayat', 'Ringkasan', 'Pengaturan']) {
        await tap(tab(name));
        await check(name);
      }
      for (final name in ['Kategori']) {
        await tester.scrollUntilVisible(
          find.text(name),
          -200,
          scrollable: find.byType(Scrollable).last,
        );
        await tap(find.text(name));
        await check('Kelola $name');
        await tap(find.byType(BackButton));
      }
      semantics.dispose();
      expect(problems, isEmpty, reason: problems.join('\n\n'));
    });
  }
}
