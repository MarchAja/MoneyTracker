import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/capture/parser.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/main.dart';

void main() {
  // Made-up sentences: they check the rules, not real bank messages.
  test('parser', () {
    ({int amount, String? type})? parse(String text) =>
        parseNotification('Bank', text);
    expect(parse('Pembayaran Rp23.000 ke Warung berhasil.'), (
      amount: 23000,
      type: 'expense',
    ));
    expect(parse('Kamu menerima Rp 1.500.000,00 dari Budi'), (
      amount: 1500000,
      type: 'income',
    ));
    expect(parse('Transfer IDR 25,000.00 ke Siti berhasil'), (
      amount: 25000,
      type: 'expense',
    ));
    expect(parse('Saldo kamu Rp900.000. Kamu bayar Rp10.000.'), (
      amount: 10000,
      type: 'expense',
    ));
    expect(parse('Top up Rp50.000 berhasil')?.type, null);
    // unsure: both directions, or neither
    expect(parse('Pembayaran Rp5.000 diterima')?.type, null);
    expect(parse('Transaksi Rp5.000 berhasil')?.type, null);
    expect(parse('Promo! Bayar cuma Rp1.000'), null);
    expect(parse('Kode OTP untuk bayar Rp5.000: 1234'), null);
    expect(parse('Pembayaran Rp5.000 gagal'), null);
    expect(parse('Halo, ada yang baru'), null);
  });

  // SeaBank's wording from a real phone (names replaced)
  test('parser: SeaBank', () {
    expect(
      parseNotification(
        'Transfer Masuk',
        'Kamu menerima transfer saldo senilai Rp10.000 dari BUDI SANTOSO.',
      ),
      (amount: 10000, type: 'income'),
    );
    for (final (text, amount) in [('Rp10.000', 10000), ('Rp10', 10)]) {
      expect(
        parseNotification(
          'Realtime Transfer',
          'Kamu baru melakukan transfer senilai $text kepada BUDI SANTOSO '
              'pada 05 Des 2026 19:46 (WIB). Jika kamu tidak melakukan ini, '
              'segera hubungi 1500130.',
        ),
        (amount: amount, type: 'expense'),
      );
    }
  });

  test('a version 1 database gains the draft table and keeps data', () async {
    final dir = Directory.systemTemp.createTempSync('mt');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    await db
        .into(db.wallets)
        .insert(WalletsCompanion.insert(name: 'Lama', kind: 'cash'));
    await db.customStatement('DROP TABLE notification_drafts');
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    expect(await db.pendingDrafts().get(), isEmpty);
    expect((await db.select(db.wallets).getSingle()).name, 'Lama');
    await db.close();
  });

  testWidgets('queued notification becomes a draft, then a transaction', (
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
    Map<String, Object> note(String id, String text) => {
      'id': id,
      'app': 'x.pay',
      'title': 'Pay',
      'text': text,
      'time': DateTime.now().millisecondsSinceEpoch,
    };
    // the same event twice, one promo, one with an unclear direction
    var queue = [
      note('a', 'Pembayaran Rp18.000 berhasil'),
      note('a', 'Pembayaran Rp18.000 berhasil'),
      note('b', 'Promo Rp1.000'),
      note('c', 'Transaksi Rp7.000 berhasil'),
    ];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('money_tracker/capture'),
      (call) async {
        switch (call.method) {
          case 'status':
            return {
              'enabled': true,
              'access': true,
              'apps': jsonEncode({'x.pay': 0}),
              'last': jsonEncode(note('z', 'Halo saja')),
            };
          case 'pending':
            return jsonEncode(queue);
          case 'acknowledge':
            queue = [];
        }
        return null;
      },
    );
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<int> spent() async => (await db.totals().getSingle()).expense;

    await tester.pumpWidget(MoneyTrackerApp(db: db));
    await tester.pumpAndSettle();
    expect(queue, isEmpty);
    expect(await db.pendingDrafts().get(), hasLength(2));
    expect(await spent(), 0);

    // Pengaturan shows what was last read and what came of it
    await tap(find.text('Pengaturan'));
    expect(
      find.textContaining('Halo saja\nHasil: tidak dikenali'),
      findsOneWidget,
    );
    await tap(find.text('Beranda'));

    await tap(find.text('2 transaksi perlu dikonfirmasi'));
    // unclear direction: nothing is saved until a type is chosen
    final unclear = find.ancestor(
      of: find.textContaining('Arah belum jelas'),
      matching: find.byType(Column),
    );
    await tap(find.descendant(of: unclear.first, matching: find.text('Tolak')));
    await tap(find.text('Periksa'));
    await tap(find.text('Kategori'));
    await tap(find.text('Makan & Minum').last);
    await tap(find.text('Simpan'));
    expect(await spent(), 18000);
    expect(await db.pendingDrafts().get(), isEmpty);
    final rows = await db.select(db.notificationDrafts).get();
    expect(rows.map((d) => d.rawText), everyElement(null));

    // undo brings the draft back
    await tap(find.text('Urungkan'));
    expect(await spent(), 0);
    expect(await db.pendingDrafts().get(), hasLength(1));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await db.close();
  });
}
