import 'dart:convert';

import '../data/database.dart';

// 2 added bills and their members; version 1 files still restore
const _version = 2;

/// Everything the user entered. Notification drafts stay out.
Future<String> backupJson(AppDatabase db) => db.transaction(
  () async => jsonEncode({
    'format_version': _version,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'wallets': await db.select(db.wallets).get(),
    'categories': await db.select(db.categories).get(),
    'transactions': await db.select(db.transactions).get(),
    'bills': await db.select(db.bills).get(),
    'bill_members': await db.select(db.billMembers).get(),
  }),
);

typedef Backup = ({
  List<Wallet> wallets,
  List<Category> categories,
  List<Entry> entries,
  List<Bill> bills,
  List<Member> members,
});

/// Throws [FormatException] with a message meant for the user.
Backup parseBackup(String source) {
  const invalid = FormatException('Berkas ini bukan backup MoneyTracker.');
  try {
    final map = jsonDecode(source) as Map<String, dynamic>;
    final version = map['format_version'] as int;
    if (version > _version) {
      throw const FormatException(
        'Backup dibuat oleh versi aplikasi yang lebih baru.',
      );
    }
    if (version < 1) throw invalid;
    List<T> rows<T>(String key, T Function(Map<String, dynamic>) read) => [
      for (final row in map[key] as List) read(row as Map<String, dynamic>),
    ];
    return (
      wallets: rows('wallets', Wallet.fromJson),
      categories: rows('categories', Category.fromJson),
      entries: rows('transactions', Entry.fromJson),
      bills: version < 2 ? <Bill>[] : rows('bills', Bill.fromJson),
      members: version < 2 ? <Member>[] : rows('bill_members', Member.fromJson),
    );
  } on FormatException catch (e) {
    // jsonDecode's own messages are not for users
    throw e.source == null && e.offset == null ? e : invalid;
  } on TypeError {
    throw invalid;
  }
}

/// Replaces everything. The database constraints reject bad rows, and the
/// transaction then leaves the old data untouched.
Future<void> restoreBackup(AppDatabase db, Backup backup) =>
    db.transaction(() async {
      await db.delete(db.billMembers).go();
      await db.delete(db.bills).go();
      await db.delete(db.transactions).go();
      await db.delete(db.categories).go();
      await db.delete(db.wallets).go();
      await db.batch((b) {
        b.insertAll(db.wallets, backup.wallets);
        b.insertAll(db.categories, backup.categories);
        b.insertAll(db.transactions, backup.entries);
        b.insertAll(db.bills, backup.bills);
        b.insertAll(db.billMembers, backup.members);
      });
      await db.linkSplitExpenses();
    });

// quoted, and a leading ' stops spreadsheets running the text as a formula
String _cell(String? text) {
  var value = text ?? '';
  if (value.startsWith(RegExp(r'[=+\-@\t\r]'))) value = "'$value";
  return '"${value.replaceAll('"', '""')}"';
}

Future<String> exportCsv(AppDatabase db) async {
  final rows = await db.entries('0000-01-01', '9999-12-31', -1).get();
  return [
    // the BOM makes Excel read UTF-8
    '﻿tanggal,jenis,nominal,kategori,catatan',
    for (final e in rows.reversed)
      [
        e.date,
        e.type,
        '${e.amount}',
        _cell(e.categoryName),
        _cell(e.note),
      ].join(','),
    '',
  ].join('\r\n');
}
