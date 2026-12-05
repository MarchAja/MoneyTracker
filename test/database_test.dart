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

  Future<List<int>> balances() async => [
    for (final w in await db.walletBalances().get()) w.balance,
  ];

  test('default categories are seeded', () async {
    final all = await db.select(db.categories).get();
    expect(all.where((c) => c.type == 'expense'), hasLength(11));
    expect(all.where((c) => c.type == 'income'), hasLength(5));
  });

  test('balance follows insert, transfer, edit and delete', () async {
    expect(await balances(), [1000000, 0]);

    await add('income', 500000, category: salary);
    final expense = await add('expense', 200000, category: food);
    final transfer = await add('transfer', 100000, to: ewallet);
    expect(await balances(), [1200000, 100000]);

    await (db.update(db.transactions)..where((t) => t.id.equals(expense)))
        .write(const TransactionsCompanion(amount: Value(50000)));
    expect(await balances(), [1350000, 100000]);

    await (db.delete(
      db.transactions,
    )..where((t) => t.id.equals(transfer))).go();
    expect(await balances(), [1450000, 0]);
  });

  test('balance may go negative', () async {
    await add('expense', 1, wallet: ewallet, category: food);
    expect(await balances(), [1000000, -1]);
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
    expect(await balances(), [1000000, 0]);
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
