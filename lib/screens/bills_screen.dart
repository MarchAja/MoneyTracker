import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';

const _red = TextStyle(color: expenseColor);

/// Whole Rupiah shares that add up to [total]; the first ones take the rest.
List<int> splitEvenly(int total, int people) => [
  for (var i = 0; i < people; i++)
    total ~/ people + (i < total % people ? 1 : 0),
];

/// A field that takes whole Rupiah.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(12),
    ],
    decoration: InputDecoration(labelText: label, prefixText: 'Rp '),
  );
}

int _read(TextEditingController c) => int.tryParse(c.text) ?? 0;

/// All split bills and pools.
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  late final _bills = widget.db.billList().watch();

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Patungan & split bill'),
      backgroundColor: background,
    ),
    floatingActionButton: FilledButton(
      style: primaryStyle,
      onPressed: () => _open(BillFormScreen(db: widget.db)),
      child: const Text('+ Buat'),
    ),
    body: StreamBuilder(
      stream: _bills,
      builder: (context, snapshot) {
        final bills = snapshot.data ?? [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 90),
          children: [
            if (bills.isEmpty)
              const Text(
                'Belum ada. Split bill: kamu membayar dulu, teman mengganti. '
                'Patungan: mengumpulkan uang untuk satu tujuan.',
                style: TextStyle(color: muted),
              ),
            for (final b in bills)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: IconBadge(
                      b.kind == 'split'
                          ? Icons.call_split
                          : Icons.savings_outlined,
                    ),
                    title: Text(b.title),
                    subtitle: Text(
                      b.kind == 'split'
                          ? b.unpaid == 0
                                ? 'Split bill · lunas'
                                : 'Split bill · belum dibayar '
                                      '${formatRupiah(b.unpaid)}'
                          : 'Patungan · terkumpul '
                                '${formatRupiah(b.collected)} dari '
                                '${formatRupiah(b.amount)}',
                    ),
                    trailing: const Icon(Icons.chevron_right, color: muted),
                    onTap: () => _open(
                      BillScreen(
                        db: widget.db,
                        bill: Bill(
                          id: b.id,
                          kind: b.kind,
                          title: b.title,
                          amount: b.amount,
                          date: b.date,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// One bill: who has paid.
class BillScreen extends StatefulWidget {
  const BillScreen({super.key, required this.db, required this.bill});

  final AppDatabase db;
  final Bill bill;

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  late final _members = widget.db.membersOf(widget.bill.id).watch();

  Future<void> _delete() async {
    final split = widget.bill.kind == 'split';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus "${widget.bill.title}"?'),
        content: Text(
          'Daftar peserta ikut terhapus dan tidak bisa dikembalikan.'
          '${split ? ' Pengeluaran bagianmu tetap ada di Riwayat.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).pop();
    await (widget.db.delete(
      widget.db.bills,
    )..where((b) => b.id.equals(widget.bill.id))).go();
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final db = widget.db;
    return Scaffold(
      appBar: AppBar(
        title: Text(bill.title),
        backgroundColor: background,
        actions: [
          IconButton(
            tooltip: 'Hapus patungan',
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
        ],
      ),
      body: StreamBuilder(
        stream: _members,
        builder: (context, snapshot) {
          final members = snapshot.data ?? [];
          final paid = members
              .where((m) => m.paid)
              .fold(0, (sum, m) => sum + m.amount);
          final owed = members.fold(0, (sum, m) => sum + m.amount);
          final goal = bill.kind == 'split' ? owed : bill.amount;
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      bill.kind == 'split'
                          ? 'Total tagihan ${formatRupiah(bill.amount)}'
                          : 'Target ${formatRupiah(bill.amount)}',
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${formatRupiah(paid)} dari ${formatRupiah(goal)}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: goal == 0 ? 0 : (paid / goal).clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                      color: accent,
                      backgroundColor: line,
                      semanticsLabel: 'Terkumpul',
                    ),
                  ],
                ),
              ),
              const SectionTitle('Sudah bayar?'),
              AppCard(
                child: Column(
                  children: [
                    for (final m in members)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.name),
                        subtitle: Text(formatRupiah(m.amount)),
                        value: m.paid,
                        onChanged: (on) =>
                            (db.update(db.billMembers)
                                  ..where((x) => x.id.equals(m.id)))
                                .write(BillMembersCompanion(paid: Value(on))),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A new split bill or pool.
// shortcut: dated today and not editable afterwards (delete and redo); add
// editing when that proves annoying.
class BillFormScreen extends StatefulWidget {
  const BillFormScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<BillFormScreen> createState() => _BillFormScreenState();
}

class _BillFormScreenState extends State<BillFormScreen> {
  var _kind = 'split';
  final _title = TextEditingController();
  final _total = TextEditingController();
  final _people = [(TextEditingController(), TextEditingController())];
  late final _categories = widget.db.categoriesByUse('expense').get();
  int? _categoryId;
  String? _error;
  var _saving = false;

  bool get _split => _kind == 'split';

  int get _others => _people.fold(0, (sum, p) => sum + _read(p.$2));

  @override
  void dispose() {
    for (final c in [
      _title,
      _total,
      for (final p in _people) ...[p.$1, p.$2],
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _even() {
    final total = _read(_total);
    // in a split bill you are one more person, and take the leftover rupiah
    final shares = splitEvenly(total, _people.length + (_split ? 1 : 0));
    setState(() {
      for (final (i, p) in _people.indexed) {
        p.$2.text = '${shares[i + (_split ? 1 : 0)]}';
      }
      _error = total == 0 ? 'Isi total dulu' : null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final total = _read(_total);
    final title = _title.text.trim();
    final mine = total - _others;
    final error = title.isEmpty
        ? 'Isi nama acara'
        : total == 0
        ? 'Isi total'
        : _people.any((p) => p.$1.text.trim().isEmpty || _read(p.$2) == 0)
        ? 'Isi nama dan nominal setiap orang'
        : _split && mine < 0
        ? 'Bagian teman melebihi total tagihan'
        : _split && mine > 0 && _categoryId == null
        ? 'Pilih kategori untuk bagianmu'
        : null;
    if (error != null) return setState(() => _error = error);
    _saving = true;
    final db = widget.db;
    final date = isoDate(DateTime.now());
    await db.transaction(() async {
      final id = await db
          .into(db.bills)
          .insert(
            BillsCompanion.insert(
              kind: _kind,
              title: title,
              amount: total,
              date: date,
            ),
          );
      for (final p in _people) {
        await db
            .into(db.billMembers)
            .insert(
              BillMembersCompanion.insert(
                billId: id,
                name: p.$1.text.trim(),
                amount: _read(p.$2),
              ),
            );
      }
      // only your own share is your spending
      if (_split && mine > 0) {
        await db
            .into(db.transactions)
            .insert(
              TransactionsCompanion.insert(
                type: 'expense',
                amount: mine,
                walletId: await db.walletId(),
                categoryId: Value(_categoryId),
                date: date,
                note: Value(title),
              ),
            );
      }
    });
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final mine = _read(_total) - _others;
    return Scaffold(
      appBar: AppBar(title: const Text('Buat'), backgroundColor: background),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          SegmentedButton(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'split', label: Text('Split bill')),
              ButtonSegment(value: 'pool', label: Text('Patungan')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() {
              _kind = s.first;
              _error = null;
            }),
          ),
          TextField(
            controller: _title,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: _split ? 'Nama acara' : 'Tujuan patungan',
            ),
          ),
          AmountField(
            controller: _total,
            label: _split ? 'Total tagihan' : 'Target',
            onChanged: (_) => setState(() {}),
          ),
          SectionTitle(
            _split ? 'Teman yang ikut (selain kamu)' : 'Peserta patungan',
          ),
          for (final (i, p) in _people.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: p.$1,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: 'Nama ${i + 1}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AmountField(
                    controller: p.$2,
                    label: 'Bagian ${i + 1}',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => setState(
                  () => _people.add((
                    TextEditingController(),
                    TextEditingController(),
                  )),
                ),
                child: const Text('+ Tambah orang'),
              ),
              TextButton(onPressed: _even, child: const Text('Bagi rata')),
            ],
          ),
          if (_split) ...[
            Text(
              'Bagianmu: ${formatRupiah(mine < 0 ? 0 : mine)} '
              '(dicatat sebagai pengeluaran)',
              style: const TextStyle(color: muted),
            ),
            const SizedBox(height: 12),
            FutureBuilder(
              future: _categories,
              builder: (context, snapshot) => DropdownButtonFormField<int>(
                isExpanded: true,
                menuMaxHeight: 320,
                dropdownColor: const Color(0xFF1D2D2A),
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  for (final c in snapshot.data ?? <Category>[])
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (id) => _categoryId = id,
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(_error!, textAlign: TextAlign.center, style: _red),
            ),
          FilledButton(
            style: primaryStyle,
            onPressed: _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}
