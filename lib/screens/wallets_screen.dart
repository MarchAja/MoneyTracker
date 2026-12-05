import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';

class WalletsScreen extends StatefulWidget {
  const WalletsScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends State<WalletsScreen> {
  late final _wallets =
      (widget.db.select(widget.db.wallets)..orderBy([
            (w) => OrderingTerm(expression: w.sortOrder),
            (w) => OrderingTerm(expression: w.id),
          ]))
          .watch();

  Future<void> _edit(Wallet? old, int count) async {
    var name = old?.name ?? '';
    var kind = old?.kind ?? 'bank';
    var initial = '${old?.initialBalance ?? ''}';
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: Text(old == null ? 'Dompet baru' : 'Ubah dompet'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(labelText: 'Nama dompet'),
                  onChanged: (v) => name = v,
                ),
                DropdownButtonFormField(
                  initialValue: kind,
                  decoration: const InputDecoration(labelText: 'Jenis'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Tunai')),
                    DropdownMenuItem(value: 'bank', child: Text('Bank')),
                    DropdownMenuItem(value: 'ewallet', child: Text('E-wallet')),
                  ],
                  onChanged: (v) => setDialog(() => kind = v!),
                ),
                TextFormField(
                  initialValue: initial,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^-?\d{0,12}')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Saldo awal',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (v) => initial = v,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (save != true || name.trim().isEmpty) return;
    final db = widget.db;
    final data = WalletsCompanion(
      name: Value(name.trim()),
      kind: Value(kind),
      initialBalance: Value(int.tryParse(initial) ?? 0),
    );
    if (old == null) {
      await db.into(db.wallets).insert(data.copyWith(sortOrder: Value(count)));
    } else {
      await (db.update(
        db.wallets,
      )..where((w) => w.id.equals(old.id))).write(data);
    }
  }

  Future<void> _archive(Wallet wallet, List<Wallet> all) async {
    final db = widget.db;
    if (!wallet.archived) {
      if (all.where((w) => !w.archived).length == 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Minimal satu dompet harus aktif')),
        );
        return;
      }
      final balance = (await db.walletBalances().get())
          .firstWhere((w) => w.id == wallet.id)
          .balance;
      if (balance != 0) {
        if (!mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Arsipkan ${wallet.name}?'),
            content: Text(
              'Saldonya masih ${formatRupiah(balance)} dan tetap dihitung '
              'dalam total.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Arsipkan'),
              ),
            ],
          ),
        );
        if (ok != true) return;
      }
    }
    await (db.update(db.wallets)..where((w) => w.id.equals(wallet.id))).write(
      WalletsCompanion(archived: Value(!wallet.archived)),
    );
  }

  Future<void> _reorder(List<Wallet> list, int from, int to) async {
    final db = widget.db;
    final ids = [for (final w in list) w.id];
    ids.insert(to, ids.removeAt(from));
    await db.transaction(() async {
      for (final (i, id) in ids.indexed) {
        await (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
          WalletsCompanion(sortOrder: Value(i)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _wallets,
    builder: (context, snapshot) {
      final list = snapshot.data ?? <Wallet>[];
      return Scaffold(
        appBar: AppBar(
          title: const Text('Dompet'),
          backgroundColor: background,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(null, list.length),
          label: const Text('+ Dompet'),
        ),
        body: ReorderableListView(
          padding: const EdgeInsets.only(bottom: 90),
          onReorderItem: (from, to) => _reorder(list, from, to),
          children: [
            for (final w in list)
              ListTile(
                key: ValueKey(w.id),
                leading: IconBadge(walletIcons[w.kind] ?? Icons.wallet),
                title: Text(w.name),
                subtitle: w.archived ? const Text('Diarsipkan') : null,
                onTap: () => _edit(w, list.length),
                trailing: Padding(
                  padding: const EdgeInsets.only(right: 24),
                  child: IconButton(
                    tooltip: w.archived ? 'Aktifkan' : 'Arsipkan',
                    icon: Icon(
                      w.archived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                    ),
                    onPressed: () => _archive(w, list),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
