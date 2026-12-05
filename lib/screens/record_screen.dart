import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';
import '../widgets/motion.dart';
import 'bills_screen.dart' show AmountField;

const _maxAmount = 999999999999;

/// What the form returns after a new save or a delete: the message, and how to
/// take it back.
typedef Undo = (String, Future<void> Function());

void showUndo(ScaffoldMessengerState messenger, Undo? undo) {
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

/// Opens the form as a pop up over the current screen, then offers "Urungkan".
Future<void> openRecord(
  BuildContext context,
  AppDatabase db, {
  Entry? entry,
  Draft? draft,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  // a leftover message would cover the keypad
  messenger.removeCurrentSnackBar();
  showUndo(
    messenger,
    await showModalBottomSheet<Undo>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF121C1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => RecordScreen(db: db, entry: entry, draft: draft),
    ),
  );
}

/// The form for a new entry, an edit, or a notification draft.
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
  // shown inside the pop up: a snack bar would be hidden behind it
  String? _error;
  var _saving = false;

  /// Paid from two sources: [first] covers [amount], [second] the rest.
  // shortcut: two sources at most; make it a list if three are ever needed.
  ({String first, int amount, String second})? _split;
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
    if (mounted) setState(() => _categories = categories);
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _missingAmount = false;
      _error = null;
      if (key.isEmpty) {
        _amount ~/= 10;
        return;
      }
      final next = int.parse('$_amount$key');
      if (next <= _maxAmount) _amount = next;
    });
  }

  void _warn(String message) => setState(() => _error = message);

  Future<void> _save() async {
    if (_saving) return;
    if (_type.isEmpty) return _warn('Pilih jenis transaksi');
    if (_amount == 0) {
      setState(() => _missingAmount = true);
      return;
    }
    if (!(_categories[_type] ?? []).any((c) => c.id == _categoryId)) {
      return _warn('Pilih kategori');
    }
    final split = _type == 'expense' ? _split : null;
    if (split != null && split.amount >= _amount) {
      return _warn('Bagian pertama harus lebih kecil dari total');
    }
    _saving = true;
    final db = widget.db;
    final old = widget.entry;
    final data = TransactionsCompanion(
      type: Value(_type),
      amount: Value(_amount),
      categoryId: Value(_categoryId),
      date: Value(isoDate(_date)),
      note: Value(_note.isEmpty ? null : _note),
    );
    try {
      (String, Future<void> Function())? undo;
      if (old == null) {
        final draft = widget.draft;
        // two sources become two entries, each noting where the money came from
        final parts = split == null
            ? [(_amount, _note)]
            : [
                for (final (amount, source) in [
                  (split.amount, split.first),
                  (_amount - split.amount, split.second),
                ])
                  (
                    amount,
                    [if (_note.isNotEmpty) _note, 'via $source'].join(' · '),
                  ),
              ];
        final ids = await db.transaction(() async {
          final wallet = await db.walletId();
          final ids = [
            for (final (amount, note) in parts)
              await db
                  .into(db.transactions)
                  .insert(
                    data.copyWith(
                      walletId: Value(wallet),
                      amount: Value(amount),
                      note: Value(note.isEmpty ? null : note),
                    ),
                  ),
          ];
          if (draft != null) await closeDraft(db, draft.id, 'accepted');
          return ids;
        });
        undo = (
          'Tersimpan',
          () => db.transaction(() async {
            await (db.delete(
              db.transactions,
            )..where((t) => t.id.isIn(ids))).go();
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

  Future<void> _editSplit() async {
    final first = TextEditingController(text: _split?.first);
    final amount = TextEditingController(text: _split?.amount.toString());
    final second = TextEditingController(text: _split?.second);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bayar terpisah'),
        scrollable: true,
        content: Column(
          children: [
            TextField(
              controller: first,
              decoration: const InputDecoration(
                labelText: 'Sumber pertama',
                hintText: 'misal GoPay',
              ),
            ),
            AmountField(controller: amount, label: 'Dibayar sumber pertama'),
            TextField(
              controller: second,
              decoration: const InputDecoration(
                labelText: 'Sumber kedua (sisanya)',
                hintText: 'misal Tunai',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Tidak dipisah'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pakai'),
          ),
        ],
      ),
    );
    final value = int.tryParse(amount.text) ?? 0;
    final a = first.text.trim();
    final b = second.text.trim();
    if (result == null || !mounted) return;
    setState(() {
      final complete = a.isNotEmpty && b.isNotEmpty && value > 0;
      _split = result && complete ? (first: a, amount: value, second: b) : null;
      _error = result && !complete ? 'Isi kedua sumber dan nominalnya' : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(_date, DateTime.now());
    final categories = _categories[_type] ?? <Category>[];
    // scrolls only when large system text makes the pop up taller than allowed
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 10, 6),
            child: Row(
              children: [
                Expanded(child: PageTitle(_editing ? 'Ubah' : 'Catat')),
                if (_editing)
                  IconButton(
                    tooltip: 'Hapus transaksi',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _delete,
                  ),
                IconButton(
                  tooltip: 'Tutup',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'expense', label: Text('Pengeluaran')),
                    ButtonSegment(value: 'income', label: Text('Pemasukan')),
                  ],
                  selected: {if (_type.isNotEmpty) _type},
                  emptySelectionAllowed: _type.isEmpty,
                  onSelectionChanged: (s) => setState(() {
                    _type = s.first;
                    _categoryId = null;
                    _error = null;
                  }),
                ),
                if (widget.draft?.rawText case final raw?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(raw, style: const TextStyle(color: muted)),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      formatRupiah(_amount),
                      key: const Key('amount'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: _missingAmount ? expenseColor : ink,
                      ),
                    ),
                  ),
                ),
                DropdownButtonFormField<int>(
                  // a new list for each type starts empty
                  key: ValueKey('$_type ${categories.length}'),
                  initialValue: categories.any((c) => c.id == _categoryId)
                      ? _categoryId
                      : null,
                  isExpanded: true,
                  // a short, scrolling list instead of one that fills the screen
                  menuMaxHeight: 320,
                  borderRadius: BorderRadius.circular(16),
                  dropdownColor: const Color(0xFF1D2D2A),
                  decoration: InputDecoration(
                    labelText: 'Kategori',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          children: [
                            Icon(
                              categoryIcons[c.icon] ?? Icons.more_horiz,
                              color: accent,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (id) => setState(() {
                    _categoryId = id;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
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
                    if (!_editing && _type == 'expense')
                      ActionChip(
                        label: Text(
                          _split == null
                              ? 'Bayar terpisah'
                              : 'Bayar terpisah ✓',
                        ),
                        onPressed: _editSplit,
                      ),
                  ],
                ),
                if (_missingAmount || _error != null || _type.isEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _missingAmount
                          ? 'Isi nominal dulu'
                          : _error ?? 'Pilih dulu: pengeluaran atau pemasukan',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: expenseColor),
                    ),
                  ),
              ],
            ),
          ),
          _Keypad(onPress: _press),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 0, 21, 14),
            child: Pressable(
              child: FilledButton(
                style: primaryStyle.copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size.fromHeight(50),
                  ),
                ),
                onPressed: _save,
                child: const Text('Simpan'),
              ),
            ),
          ),
        ],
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
                    child: Pressable(
                      child: FilledButton(
                        key: Key('key-$key'),
                        style: raisedStyle().copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size.fromHeight(48),
                          ),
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
                ),
            ],
          ),
      ],
    ),
  );
}
