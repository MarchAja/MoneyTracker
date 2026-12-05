import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/screens/bills_screen.dart';

void main() {
  test('even shares add up to the total', () {
    expect(splitEvenly(100000, 3), [33334, 33333, 33333]);
    expect(splitEvenly(2, 3), [1, 1, 0]);
  });

  testWidgets('split bill, then a payment from two sources', (tester) async {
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
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> type(String label, String text) async {
      await tester.enterText(find.widgetWithText(TextField, label), text);
      await tester.pumpAndSettle();
    }

    Future<int> spent() async => (await db.totals().getSingle()).expense;

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();

    await tap(find.text('Patungan & split bill'));
    await tap(find.text('+ Buat'));
    await type('Nama acara', 'Makan malam');
    await type('Total tagihan', '100000');
    await type('Nama 1', 'Budi');
    await tap(find.text('+ Tambah orang'));
    await type('Nama 2', 'Siti');
    await tap(find.text('Bagi rata'));
    await tap(find.text('Simpan'));
    expect(find.text('Pilih kategori untuk bagianmu'), findsOneWidget);
    await tap(find.text('Kategori'));
    await tap(find.text('Makan & Minum').last);
    await tap(find.text('Simpan'));

    // only your own share is spending
    expect(await spent(), 33334);
    var bill = (await db.billList().get()).single;
    expect((bill.unpaid, bill.collected), (66666, 0));

    await tap(find.text('Makan malam'));
    await tap(find.text('Budi'));
    bill = (await db.billList().get()).single;
    expect((bill.unpaid, bill.collected), (33333, 33333));
    expect(await spent(), 33334);

    await tap(find.byTooltip('Hapus patungan'));
    await tap(find.text('Hapus'));
    expect(await db.billList().get(), isEmpty);
    expect(await db.select(db.billMembers).get(), isEmpty);
    await tap(find.byType(BackButton));

    // a pool: members pay toward the target, the totals do not move
    await tap(find.text('Patungan & split bill'));
    await tap(find.text('+ Buat'));
    await tap(find.text('Patungan'));
    await type('Tujuan patungan', 'Kado');
    await type('Target', '90000');
    await type('Nama 1', 'Budi');
    await type('Bagian 1', '50000');
    await tap(find.text('Simpan'));
    await tap(find.text('Kado'));
    await tap(find.text('Budi'));
    final pool = (await db.billList().get()).single;
    expect((pool.kind, pool.collected, pool.amount), ('pool', 50000, 90000));
    expect(await spent(), 33334);
    await tap(find.byType(BackButton));
    await tap(find.byType(BackButton));

    // two sources: two entries, one undo
    await tap(find.text('+ Catat'));
    await tap(find.byKey(const Key('key-5')));
    await tap(find.byKey(const Key('key-000')));
    await tap(find.text('Kategori'));
    await tap(find.text('Belanja').last);
    await tap(find.text('Bayar terpisah'));
    await type('Sumber pertama', 'GoPay');
    await type('Dibayar sumber pertama', '2000');
    await type('Sumber kedua (sisanya)', 'Tunai');
    await tap(find.text('Pakai'));
    await tap(find.text('Simpan'));
    final rows = await db.entries('0000-01-01', '9999-12-31', -1).get();
    expect(
      {for (final e in rows) e.note: e.amount},
      {'Makan malam': 33334, 'via GoPay': 2000, 'via Tunai': 3000},
    );
    await tap(find.text('Urungkan'));
    expect(await spent(), 33334);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await db.close();
  });
}
