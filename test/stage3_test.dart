import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets('transfer, edit, delete + undo, history, archive', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    for (final (name, kind, initial) in [
      ('BCA', 'bank', 500000),
      ('GoPay', 'ewallet', 0),
    ]) {
      await db
          .into(db.wallets)
          .insert(
            WalletsCompanion.insert(
              name: name,
              kind: kind,
              initialBalance: Value(initial),
            ),
          );
    }
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<List<int>> balances() async => [
      for (final w in await db.walletBalances().get()) w.balance,
    ];

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();

    // transfer
    await tap(find.text('+ Catat'));
    await tap(find.text('Transfer'));
    await tap(find.byKey(const Key('key-1')));
    await tap(find.byKey(const Key('key-0')));
    await tap(find.byKey(const Key('key-0')));
    await tap(find.byKey(const Key('key-000')));
    await tap(find.text('Simpan'));
    expect(await balances(), [400000, 100000]);
    expect(find.text('BCA ke GoPay'), findsOneWidget);

    // edit: delete one digit of 100000
    await tap(find.text('BCA ke GoPay'));
    await tap(find.byKey(const Key('key-')));
    await tap(find.text('Simpan'));
    expect(await balances(), [490000, 10000]);

    // delete, then undo
    await tap(find.text('BCA ke GoPay'));
    await tap(find.byTooltip('Hapus transaksi'));
    expect(await balances(), [500000, 0]);
    await tap(find.text('Urungkan'));
    expect(await balances(), [490000, 10000]);

    // history lists it
    await tap(find.text('Riwayat'));
    expect(find.text('BCA ke GoPay'), findsOneWidget);
    await tap(find.byTooltip('Bulan sebelumnya'));
    expect(find.text('Tidak ada transaksi'), findsOneWidget);

    // archiving a wallet that holds money asks first; total keeps it
    await tap(find.text('Pengaturan'));
    await tap(find.text('Dompet'));
    await tap(find.byTooltip('Arsipkan').last);
    await tap(find.widgetWithText(TextButton, 'Arsipkan'));
    expect((await db.walletBalances().get()).last.archived, isTrue);
    // the last active wallet cannot be archived
    await tap(find.byTooltip('Arsipkan'));
    expect(find.text('Minimal satu dompet harus aktif'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tap(find.text('Beranda'));
    expect(find.text('GoPay (arsip)'), findsOneWidget);
    expect(find.text('Rp500.000'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await db.close();
  });
}
