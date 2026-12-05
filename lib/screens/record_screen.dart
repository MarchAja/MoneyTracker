import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';

const _maxAmount = 999999999999;

/// Opens the form and shows "Urungkan" after a new save or a delete.
Future<void> openRecord(
  BuildContext context,
  AppDatabase db, {
  int? editId,
  Draft? draft,
}) async {
  final entry = editId == null
      ? null
      : await (db.select(
          db.transactions,
        )..where((t) => t.id.equals(editId))).getSingleOrNull();
  if (!context.mounted || (editId != null && entry == null)) return;
  final messenger = ScaffoldMessenger.of(context);
  // a leftover message would cover the keypad
  messenger.removeCurrentSnackBar();
  final undo = await Navigator.of(context)
      .push<(String, Future<void> Function())>(
        MaterialPageRoute(
          builder: (_) => RecordScreen(db: db, entry: entry, draft: draft),
        ),
      );
  if (undo == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(undo.$1),
        behavior: SnackBarBehavior.floating,
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: 'Urungkan', onPressed: () => undo.$2()),
      ),
    );
}

/// New entry: tapping a category saves. Editing and transfers use "Simpan".
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, required this.db, this.entry, this.draft});

  final AppDatabase db;
  final Entry? entry;

  /// A notification being confirmed; saving accepts it.
  final Draft? draft;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late var _type =
      widget.entry?.type ??
      (widget.draft == null ? 'expense' : widget.draft!.type ?? '');
  late var _amount = widget.entry?.amount ?? widget.draft?.amount ?? 0;
  late var _date = widget.entry != null
      ? DateTime.parse(widget.entry!.date)
      : widget.draft != null
      ? DateTime.fromMillisecondsSinceEpoch(widget.draft!.postedAt * 1000)
      : DateTime.now();
  late var _note = widget.entry?.note ?? '';
  late var _categoryId = widget.entry?.categoryId;
  var _missingAmount = false;
  var _saving = false;
  List<Wallet> _wallets = [];
  Wallet? _wallet;
  Wallet? _toWallet;
  // Loaded once per form so the order never jumps while it is open.
  Map<String, List<Category>> _categories = {};

  bool get _editing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = widget.db;
    final entry = widget.entry;
    // archived items stay selectable on an entry that already uses them
    final wallets =
        (await (db.select(
              db.wallets,
            )..orderBy([(w) => OrderingTerm(expression: w.sortOrder)])).get())
            .where(
              (w) =>
                  !w.archived ||
                  w.id == entry?.walletId ||
                  w.id == entry?.toWalletId,
            )
            .toList();
    var last = entry?.walletId ?? await db.lastWalletId().getSingleOrNull();
    if (widget.draft case final draft?) {
      try {
        last = (await captureStatus()).apps[draft.sourceApp] ?? last;
      } on Exception {
        // no native side: keep the last used wallet
      }
    }
    final categories = {
      for (final type in ['expense', 'income'])
        type: await db.categoriesByUse(type).get(),
    };
    final used = entry?.categoryId;
    if (used != null && !categories[entry!.type]!.any((c) => c.id == used)) {
      categories[entry.type]!.add(
        await (db.select(
          db.categories,
        )..where((c) => c.id.equals(used))).getSingle(),
      );
    }
    if (!mounted) return;
    setState(() {
      _wallets = wallets;
      _wallet =
          wallets.where((w) => w.id == last).firstOrNull ?? wallets.firstOrNull;
      _toWallet =
          wallets.where((w) => w.id == entry?.toWalletId).firstOrNull ??
          wallets.where((w) => w.id != _wallet?.id).firstOrNull;
      _categories = categories;
    });
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _missingAmount = false;
      if (key.isEmpty) {
        _amount ~/= 10;
        return;
      }
      final next = int.parse('$_amount$key');
      if (next <= _maxAmount) _amount = next;
    });
  }

  void _warn(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save() async {
    final wallet = _wallet;
    final transfer = _type == 'transfer';
    if (wallet == null || _saving) return;
    if (_type.isEmpty) return _warn('Pilih jenis transaksi');
    if (_amount == 0) {
      setState(() => _missingAmount = true);
      return;
    }
    if (transfer && (_toWallet == null || _toWallet!.id == wallet.id)) {
      return _warn('Pilih dompet tujuan yang berbeda');
    }
    if (!transfer &&
        !(_categories[_type] ?? []).any((c) => c.id == _categoryId)) {
      return _warn('Pilih kategori');
    }
    _saving = true;
    final db = widget.db;
    final old = widget.entry;
    final data = TransactionsCompanion(
      type: Value(_type),
      amount: Value(_amount),
      walletId: Value(wallet.id),
      toWalletId: Value(transfer ? _toWallet!.id : null),
      categoryId: Value(transfer ? null : _categoryId),
      date: Value(isoDate(_date)),
      note: Value(_note.isEmpty ? null : _note),
    );
    try {
      (String, Future<void> Function())? undo;
      if (old == null) {
        final draft = widget.draft;
        final id = await db.transaction(() async {
          final id = await db.into(db.transactions).insert(data);
          if (draft != null) await closeDraft(db, draft.id, 'accepted');
          return id;
        });
        undo = (
          'Tersimpan',
          () => db.transaction(() async {
            await (db.delete(
              db.transactions,
            )..where((t) => t.id.equals(id))).go();
            // the draft comes back, still waiting
            if (draft != null) {
              await db.update(db.notificationDrafts).replace(draft);
            }
          }),
        );
      } else {
        await (db.update(
          db.transactions,
        )..where((t) => t.id.equals(old.id))).write(
          data.copyWith(
            updatedAt: Value(DateTime.now().millisecondsSinceEpoch ~/ 1000),
          ),
        );
      }
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(undo);
    } catch (e) {
      _saving = false;
      if (mounted) _warn('Gagal menyimpan: $e');
    }
  }

  Future<void> _delete() async {
    if (_saving) return;
    _saving = true;
    final db = widget.db;
    final old = widget.entry!;
    await (db.delete(db.transactions)..where((t) => t.id.equals(old.id))).go();
    if (mounted) {
      Navigator.of(
        context,
      ).pop(('Transaksi dihapus', () => db.into(db.transactions).insert(old)));
    }
  }

  Widget _walletPicker(
    String label,
    Wallet? selected,
    ValueChanged<Wallet> onSelected,
  ) => PopupMenuButton<Wallet>(
    tooltip: 'Pilih dompet',
    onSelected: (w) => setState(() => onSelected(w)),
    itemBuilder: (_) => [
      for (final w in _wallets) PopupMenuItem(value: w, child: Text(w.name)),
    ],
    child: Chip(
      label: Text('$label${selected?.name ?? '...'}'),
      labelStyle: const TextStyle(color: ink),
    ),
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _editNote() async {
    var text = _note;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Catatan'),
        content: TextFormField(
          initialValue: _note,
          autofocus: true,
          maxLength: 200,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (result != null) setState(() => _note = result);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(_date, DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Ubah' : 'Catat'),
        backgroundColor: background,
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Hapus transaksi',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                children: [
                  SegmentedButton(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'expense',
                        label: Text('Pengeluaran'),
                      ),
                      ButtonSegment(value: 'income', label: Text('Pemasukan')),
                      ButtonSegment(value: 'transfer', label: Text('Transfer')),
                    ],
                    selected: {if (_type.isNotEmpty) _type},
                    emptySelectionAllowed: _type.isEmpty,
                    onSelectionChanged: (s) => setState(() => _type = s.first),
                  ),
                  if (widget.draft?.rawText case final raw?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(raw, style: const TextStyle(color: muted)),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        formatRupiah(_amount),
                        key: const Key('amount'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: _missingAmount ? expenseColor : ink,
                        ),
                      ),
                    ),
                  ),
                  if (_missingAmount)
                    const Text(
                      'Isi nominal dulu',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: expenseColor),
                    ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      _walletPicker(
                        _type == 'transfer' ? 'Dari: ' : '',
                        _wallet,
                        (w) => _wallet = w,
                      ),
                      if (_type == 'transfer')
                        _walletPicker('Ke: ', _toWallet, (w) => _toWallet = w),
                      ActionChip(
                        label: Text(
                          today
                              ? 'Hari ini'
                              : MaterialLocalizations.of(context)
                                    .formatShortMonthDay(_date),
                        ),
                        onPressed: _pickDate,
                      ),
                      ActionChip(
                        label: Text(_note.isEmpty ? 'Catatan' : 'Catatan ✓'),
                        onPressed: _editNote,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _type.isEmpty
                          ? 'Pilih dulu: pengeluaran, pemasukan, atau transfer'
                          : _type == 'transfer'
                          ? (_wallets.length < 2
                                ? 'Transfer butuh dua dompet. Tambah di Pengaturan.'
                                : 'Transfer tidak dihitung sebagai pengeluaran')
                          : _editing
                          ? 'Pilih kategori, lalu Simpan'
                          : 'Ketuk kategori untuk menyimpan',
                      style: const TextStyle(color: muted),
                    ),
                  ),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.5,
                    children: [
                      for (final c in _categories[_type] ?? <Category>[])
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.all(4),
                            foregroundColor: ink,
                            backgroundColor: _editing && c.id == _categoryId
                                ? tint
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            if (_editing) {
                              setState(() => _categoryId = c.id);
                            } else {
                              _categoryId = c.id;
                              _save();
                            }
                          },
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(categoryIcons[c.icon] ?? Icons.more_horiz),
                              Text(
                                c.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_editing || _type == 'transfer')
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 21),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _save,
                  child: const Text('Simpan'),
                ),
              ),
            _Keypad(onPress: _press),
          ],
        ),
      ),
    );
  }
}

/// An empty string means delete one digit.
class _Keypad extends StatelessWidget {
  const _Keypad({required this.onPress});

  final ValueChanged<String> onPress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
    child: Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['000', '0', ''],
        ])
          Row(
            children: [
              for (final key in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: FilledButton.tonal(
                      key: Key('key-$key'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: const Color(0xFF1D2D2A),
                        foregroundColor: ink,
                      ),
                      onPressed: () => onPress(key),
                      child: key.isEmpty
                          ? const Icon(
                              Icons.backspace_outlined,
                              semanticLabel: 'Hapus',
                            )
                          : Text(key, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}
