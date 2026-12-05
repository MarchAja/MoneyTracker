import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

const _expenseCategories = [
  ('Makan & Minum', 'food'),
  ('Transportasi', 'car'),
  ('Belanja', 'bag'),
  ('Tagihan', 'bill'),
  ('Pulsa & Internet', 'phone'),
  ('Kesehatan', 'heart'),
  ('Hiburan', 'play'),
  ('Pendidikan', 'book'),
  ('Sedekah/Donasi', 'gift'),
  ('Biaya Admin', 'fee'),
  ('Lainnya', 'dots'),
];

const _incomeCategories = [
  ('Gaji', 'cash'),
  ('Bonus', 'star'),
  ('Usaha/Sampingan', 'work'),
  ('Hadiah', 'gift'),
  ('Lainnya', 'dots'),
];

@DriftDatabase(include: {'tables.drift'})
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'money_tracker'));

  @override
  int get schemaVersion => 3;

  /// The wallet every new entry belongs to; created on first use.
  Future<int> walletId() => transaction(() async {
    final first =
        await (select(wallets)
              ..orderBy([
                (w) => OrderingTerm(expression: w.archived),
                (w) => OrderingTerm(expression: w.sortOrder),
                (w) => OrderingTerm(expression: w.id),
              ])
              ..limit(1))
            .getSingleOrNull();
    return first?.id ??
        await into(wallets)
            .insert(WalletsCompanion.insert(name: 'Tunai', kind: 'cash'));
  });

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await batch((b) {
        for (final (type, list) in [
          ('expense', _expenseCategories),
          ('income', _incomeCategories),
        ]) {
          for (final (i, (name, icon)) in list.indexed) {
            b.insert(
              categories,
              CategoriesCompanion.insert(
                name: name,
                type: type,
                icon: icon,
                sortOrder: Value(i),
              ),
            );
          }
        }
      });
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(notificationDrafts);
      if (from < 3) {
        await m.createTable(bills);
        await m.createTable(billMembers);
      }
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
