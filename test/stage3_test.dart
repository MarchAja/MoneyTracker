import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:money_tracker/widgets/entry_tile.dart';

void main() {
  testWidgets('edit, delete + undo, history', (tester) async {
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

    Future<int> spent() async => (await db.totals().getSingle()).expense;

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();

    await tap(find.text('+ Catat'));
    await tap(find.byKey(const Key('key-1')));
    await tap(find.byKey(const Key('key-0')));
    await tap(find.byKey(const Key('key-000')));
    await tap(find.text('Kategori'));
    await tap(find.text('Belanja').last);
    await tap(find.text('Simpan'));
    expect(await spent(), 10000);

    // edit: delete one digit
    await tap(find.text('Belanja'));
    await tap(find.byKey(const Key('key-')));
    await tap(find.text('Simpan'));
    expect(await spent(), 1000);

    // delete, then undo
    await tap(find.text('Belanja'));
    await tap(find.byTooltip('Hapus transaksi'));
    expect(await spent(), 0);
    await tap(find.text('Urungkan'));
    expect(await spent(), 1000);

    // swipe: delete from the list, then undo
    await tester.drag(find.text('Belanja'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    // the amount sits midway between the icon and the buttons
    final icon = tester.getRect(find.byType(IconBadge).first);
    final edit = tester.getRect(find.byType(CustomSlidableAction).first);
    expect(
      tester.getCenter(find.byType(RowAmount).first).dx,
      closeTo((icon.right + 14 + edit.left) / 2, 2),
    );
    await tap(find.text('Hapus'));
    expect(await spent(), 0);
    await tap(find.text('Urungkan'));
    expect(await spent(), 1000);

    // history lists it
    await tap(find.text('Riwayat'));
    expect(find.text('Belanja'), findsOneWidget);
    await tap(find.byTooltip('Bulan sebelumnya'));
    expect(find.text('Tidak ada transaksi'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await db.close();
  });
}
