import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/data/database.dart';

void main() {
  late AppDatabase db;
  late int bank, ewallet, food, salary;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    Future<int> wallet(String name, String kind, int initial) => db
        .into(db.wallets)
        .insert(
          WalletsCompanion.insert(
            name: name,
            kind: kind,
            initialBalance: Value(initial),
          ),
        );
    bank = await wallet('BCA', 'bank', 1000000);
    ewallet = await wallet('GoPay', 'ewallet', 0);
    final all = await db.select(db.categories).get();
    food = all.firstWhere((c) => c.type == 'expense').id;
    salary = all.firstWhere((c) => c.type == 'income').id;
  });
  tearDown(() => db.close());

  Future<int> add(
    String type,
    int amount, {
    int? wallet,
    int? to,
    int? category,
    String date = '2026-01-15',
  }) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          type: type,
          amount: amount,
          walletId: wallet ?? bank,
          toWalletId: Value(to),
          categoryId: Value(category),
          date: date,
        ),
      );

  test('default categories are seeded', () async {
    final all = await db.select(db.categories).get();
    expect(all.where((c) => c.type == 'expense'), hasLength(11));
    expect(all.where((c) => c.type == 'income'), hasLength(5));
  });

  test('totals and lists follow entries and leave transfers out', () async {
    await add('income', 500000, category: salary);
    await add('expense', 200000, category: food);
    await add('transfer', 100000, to: ewallet);
    final totals = await db.totals().getSingle();
    expect((totals.income, totals.expense), (500000, 200000));
    expect(
      await db.entries('0000-01-01', '9999-12-31', -1).get(),
      hasLength(2),
    );
  });

  test('the hidden wallet is created once and then reused', () async {
    final fresh = AppDatabase(NativeDatabase.memory());
    final id = await fresh.walletId();
    expect(await fresh.walletId(), id);
    expect(await fresh.select(fresh.wallets).get(), hasLength(1));
    await fresh.close();
  });

  test('invalid transactions are rejected', () async {
    final bad = <String, Future<int> Function()>{
      'zero amount': () => add('expense', 0, category: food),
      'negative amount': () => add('expense', -1, category: food),
      'over the limit': () => add('expense', 1000000000000, category: food),
      'unknown type': () => add('gift', 1, category: food),
      'expense without category': () => add('expense', 1),
      'category of the other type': () => add('expense', 1, category: salary),
      'unknown category': () => add('expense', 1, category: 999),
      'unknown wallet': () => add('expense', 1, wallet: 999, category: food),
      'expense with destination': () =>
          add('expense', 1, to: ewallet, category: food),
      'transfer without destination': () => add('transfer', 1),
      'transfer to itself': () => add('transfer', 1, to: bank),
      'transfer with category': () =>
          add('transfer', 1, to: ewallet, category: food),
      'impossible date': () =>
          add('expense', 1, category: food, date: '2026-02-30'),
      'wrong date format': () =>
          add('expense', 1, category: food, date: '15/01/2026'),
      'future date': () =>
          add('expense', 1, category: food, date: '2999-01-01'),
    };
    for (final MapEntry(:key, :value) in bad.entries) {
      await expectLater(value(), throwsA(anything), reason: key);
    }
    expect(await db.select(db.transactions).get(), isEmpty);
  });

  test('editing to a future date is rejected', () async {
    await add('expense', 1, category: food);
    await expectLater(
      db
          .update(db.transactions)
          .write(const TransactionsCompanion(date: Value('2999-01-01'))),
      throwsA(anything),
    );
  });

  test('used wallets and categories cannot be deleted', () async {
    await add('expense', 1, category: food);
    await expectLater(
      (db.delete(db.wallets)..where((w) => w.id.equals(bank))).go(),
      throwsA(anything),
    );
    await expectLater(
      (db.delete(db.categories)..where((c) => c.id.equals(food))).go(),
      throwsA(anything),
    );
  });
}
