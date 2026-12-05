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
  int get schemaVersion => 4;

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

  /// Your share of a split bill: the total less what the others owe.
  Future<int> myShare(Bill bill) async {
    final members = await membersOf(bill.id).get();
    return members.fold<int>(bill.amount, (left, m) => left - m.amount);
  }

  /// Runs [change] on a bill's members, then moves your share of a split bill
  /// along. An expense you deleted yourself stays deleted.
  // shortcut: an amount edited by hand on that expense is overwritten here.
  Future<void> changeMembers(int billId, Future<void> Function() change) =>
      transaction(() async {
        final query = select(bills)..where((b) => b.id.equals(billId));
        final bill = await query.getSingle();
        final before = await myShare(bill);
        await change();
        if (bill.kind != 'split') return;
        final share = await myShare(bill);
        final linked = bill.entryId == null
            ? null
            : await (select(
                transactions,
              )..where((t) => t.id.equals(bill.entryId!))).getSingleOrNull();
        if (linked != null) {
          final one = update(transactions)
            ..where((t) => t.id.equals(linked.id));
          if (share > 0) {
            await one.write(
              TransactionsCompanion(
                amount: Value(share),
                updatedAt: Value(DateTime.now().millisecondsSinceEpoch ~/ 1000),
              ),
            );
          } else {
            await (delete(
              transactions,
            )..where((t) => t.id.equals(linked.id))).go();
          }
        } else if (before <= 0 && share > 0 && bill.categoryId != null) {
          // the friends covered it all until now
          await addShare(bill, share, bill.categoryId!);
        }
      });

  /// Saves your share as an expense and remembers it on the bill.
  Future<void> addShare(Bill bill, int share, int categoryId) async {
    final entry = await into(transactions).insert(
      TransactionsCompanion.insert(
        type: 'expense',
        amount: share,
        walletId: await walletId(),
        categoryId: Value(categoryId),
        date: bill.date,
        note: Value(bill.title),
      ),
    );
    await (update(bills)..where((b) => b.id.equals(bill.id))).write(
      BillsCompanion(entryId: Value(entry), categoryId: Value(categoryId)),
    );
  }

  /// Split bills saved by 1.2.0 did not remember their expense: find it again
  /// by title, date and amount.
  Future<void> linkSplitExpenses() async {
    final all = await select(bills).get();
    final taken = {for (final b in all) ?b.entryId};
    for (final bill in all) {
      if (bill.kind != 'split' || bill.entryId != null) continue;
      final share = await myShare(bill);
      final matches =
          await (select(transactions)..where(
                (t) =>
                    t.type.equals('expense') &
                    t.note.equals(bill.title) &
                    t.date.equals(bill.date) &
                    t.amount.equals(share),
              ))
              .get();
      final match = matches.where((t) => !taken.contains(t.id)).firstOrNull;
      if (match == null) continue;
      taken.add(match.id);
      await (update(bills)..where((b) => b.id.equals(bill.id))).write(
        BillsCompanion(
          entryId: Value(match.id),
          categoryId: Value(match.categoryId),
        ),
      );
    }
  }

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
      } else if (from < 4) {
        await m.addColumn(bills, bills.entryId);
        await m.addColumn(bills, bills.categoryId);
        await linkSplitExpenses();
      }
    },
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}
