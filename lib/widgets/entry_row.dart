import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../screens/record_screen.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import 'entry_tile.dart';
import 'motion.dart';

/// Share of the row (right of the icon) taken by the swiped-open buttons.
const _actions = .56;

/// The "+ Catat" button.
class RecordButton extends StatelessWidget {
  const RecordButton({super.key, required this.db});

  final AppDatabase db;

  @override
  Widget build(BuildContext context) => Pressable(
    child: FilledButton(
      style: primaryStyle.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(132, 54)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      onPressed: () => openRecord(context, db),
      child: const Text('+ Catat'),
    ),
  );
}

/// A saved entry: tap to open it, swipe left for Ubah and Hapus. While swiping,
/// the icon stays, the text leaves and only the amount is kept.
class EntryRow extends StatelessWidget {
  const EntryRow(this.db, this.entry, {super.key});

  final AppDatabase db;
  final EntriesResult entry;

  Entry get _row => Entry(
    id: entry.id,
    type: entry.type,
    amount: entry.amount,
    walletId: entry.walletId,
    toWalletId: entry.toWalletId,
    categoryId: entry.categoryId,
    date: entry.date,
    note: entry.note,
    createdAt: entry.createdAt,
    updatedAt: entry.updatedAt,
  );

  Future<void> _delete(ScaffoldMessengerState messenger) async {
    final old = _row;
    await (db.delete(db.transactions)..where((t) => t.id.equals(old.id))).go();
    showUndo(messenger, (
      'Transaksi dihapus',
      () => db.into(db.transactions).insert(old),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    final income = entry.type == 'income';
    final note = entry.note;
    return InkWell(
      onTap: () => openRecord(context, db, entry: _row),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            IconBadge(categoryIcons[entry.categoryIcon] ?? Icons.more_horiz),
            const SizedBox(width: 14),
            Expanded(
              // keeps the leaving text from passing under the icon
              child: ClipRect(
                child: Slidable(
                  key: ValueKey(entry.id),
                  groupTag: 'entries',
                  endActionPane: ActionPane(
                    motion: const DrawerMotion(),
                    extentRatio: _actions,
                    children: [
                      _action(
                        'Ubah',
                        Icons.edit_outlined,
                        tint,
                        accent,
                        () => openRecord(context, db, entry: _row),
                      ),
                      _action(
                        'Hapus',
                        Icons.delete_outline,
                        const Color(0xFF3A2218),
                        expenseColor,
                        () => _delete(messenger),
                      ),
                    ],
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: LayoutBuilder(
                      builder: (context, row) => Row(
                        children: [
                          Expanded(
                            child: _OnSwipe(
                              // gone before the buttons are half way out
                              builder: (open, child) => Opacity(
                                opacity: (1 - open * 2).clamp(0, 1),
                                child: child,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(note ?? entry.categoryName ?? ''),
                                  if (note != null)
                                    Text(
                                      entry.categoryName ?? '',
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          _OnSwipe(
                            // widens to the part left in view, amount centred
                            builder: (open, child) => ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: row.maxWidth * (1 - _actions) * open,
                              ),
                              child: Align(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: child,
                              ),
                            ),
                            child: RowAmount(
                              '${income ? '+' : '−'}${formatRupiah(entry.amount)}',
                              color: income ? incomeColor : expenseColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(
    String label,
    IconData icon,
    Color background,
    Color color,
    VoidCallback onPressed,
  ) => CustomSlidableAction(
    onPressed: (_) => onPressed(),
    backgroundColor: background,
    foregroundColor: color,
    borderRadius: BorderRadius.circular(14),
    padding: const EdgeInsets.all(4),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    ),
  );
}

/// Rebuilds with how far the row is swiped open, from 0 to 1.
class _OnSwipe extends StatelessWidget {
  const _OnSwipe({required this.builder, required this.child});

  final Widget Function(double open, Widget child) builder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = Slidable.of(context)!.animation;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) =>
          builder((animation.value / _actions).clamp(0, 1), child!),
    );
  }
}
