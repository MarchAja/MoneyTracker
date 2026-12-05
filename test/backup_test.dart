import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/util/backup.dart';

void main() {
  late AppDatabase source, target;
  setUp(() async {
    source = AppDatabase(NativeDatabase.memory());
    target = AppDatabase(NativeDatabase.memory());
    for (final name in ['Tunai', 'Bank']) {
      await source
          .into(source.wallets)
          .insert(WalletsCompanion.insert(name: name, kind: 'cash'));
    }
    await source
        .into(source.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: 'expense',
            amount: 15000,
            walletId: 1,
            categoryId: const Value(1),
            date: '2026-01-02',
            note: const Value('=HYPERLINK("x"), dua'),
          ),
        );
    await source
        .into(source.transactions)
        .insert(
          TransactionsCompanion.insert(
            type: 'transfer',
            amount: 5000,
            walletId: 1,
            toWalletId: const Value(2),
            date: '2026-01-03',
          ),
        );
    final bill = await source
        .into(source.bills)
        .insert(
          BillsCompanion.insert(
            kind: 'split',
            title: 'Makan',
            amount: 90000,
            date: '2026-01-04',
          ),
        );
    await source
        .into(source.billMembers)
        .insert(
          BillMembersCompanion.insert(
            billId: bill,
            name: 'Budi',
            amount: 30000,
          ),
        );
  });
  tearDown(() async {
    await source.close();
    await target.close();
  });

  // everything but the timestamp of the backup itself
  Future<Map<String, dynamic>> data(AppDatabase db) async =>
      (jsonDecode(await backupJson(db)) as Map<String, dynamic>)
        ..remove('created_at');

  test('restoring into a fresh database gives identical data', () async {
    await restoreBackup(target, parseBackup(await backupJson(source)));
    expect(await data(target), await data(source));
  });

  test('a version 1 file, without bills, still restores', () async {
    final old = await data(source)
      ..remove('bills')
      ..remove('bill_members')
      ..['format_version'] = 1;
    await restoreBackup(target, parseBackup(jsonEncode(old)));
    expect(await target.select(target.transactions).get(), hasLength(2));
    expect(await target.select(target.bills).get(), isEmpty);
  });

  test('bad files are refused and change nothing', () async {
    final good = await backupJson(source);
    for (final bad in [
      'bukan json',
      '[]',
      '{"format_version":1}',
      good.replaceFirst('"amount":15000', '"amount":"15000"'),
    ]) {
      expect(() => parseBackup(bad), throwsFormatException, reason: bad);
    }
    expect(
      () => parseBackup(
        good.replaceFirst('"format_version":2', '"format_version":3'),
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('lebih baru'),
        ),
      ),
    );

    // well formed, but a row breaks a database rule: rolled back as a whole
    await restoreBackup(target, parseBackup(good));
    final before = await data(target);
    for (final bad in [
      good.replaceFirst('"amount":5000', '"amount":-5000'),
      good.replaceFirst('"to_wallet_id":2', '"to_wallet_id":99'),
    ]) {
      await expectLater(
        restoreBackup(target, parseBackup(bad)),
        throwsException,
      );
      expect(await data(target), before);
    }
  });

  test('CSV neutralizes formulas and quotes text', () async {
    final lines = (await exportCsv(source)).split('\r\n');
    expect(
      lines[1],
      '2026-01-02,expense,15000,"Makan & Minum",'
      '"\'=HYPERLINK(""x""), dua"',
    );
    expect(lines, hasLength(3)); // header, one entry, no transfer
  });
}
