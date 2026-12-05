import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';

const categoryIcons = {
  'food': Icons.restaurant_outlined,
  'car': Icons.directions_car_outlined,
  'bag': Icons.shopping_bag_outlined,
  'bill': Icons.receipt_long_outlined,
  'phone': Icons.smartphone_outlined,
  'heart': Icons.favorite_outline,
  'play': Icons.smart_display_outlined,
  'book': Icons.menu_book_outlined,
  'gift': Icons.card_giftcard_outlined,
  'fee': Icons.percent,
  'cash': Icons.payments_outlined,
  'star': Icons.star_outline,
  'work': Icons.work_outline,
  'dots': Icons.more_horiz,
};

const walletIcons = {
  'cash': Icons.payments_outlined,
  'bank': Icons.account_balance_outlined,
  'ewallet': Icons.account_balance_wallet_outlined,
};

/// Calendar date as stored: 2026-01-31.
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(icon, color: accent, size: 20),
  );
}

/// A value at the end of a row. It shrinks instead of pushing the title off:
/// large amounts and large system text would otherwise take the whole width.
class RowAmount extends StatelessWidget {
  const RowAmount(this.text, {super.key, this.color = ink});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * .4,
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class EntryTile extends StatelessWidget {
  const EntryTile(this.entry, {super.key, required this.onTap});

  final EntriesResult entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final transfer = entry.type == 'transfer';
    final income = entry.type == 'income';
    final note = entry.note;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: IconBadge(
        transfer
            ? Icons.swap_horiz
            : categoryIcons[entry.categoryIcon] ?? Icons.more_horiz,
      ),
      title: Text(note ?? entry.categoryName ?? 'Transfer'),
      subtitle: Text(
        transfer
            ? '${entry.walletName} ke ${entry.toWalletName}'
            : note == null
            ? entry.walletName
            : '${entry.categoryName} · ${entry.walletName}',
      ),
      trailing: RowAmount(
        transfer
            ? formatRupiah(entry.amount)
            : '${income ? '+' : '−'}${formatRupiah(entry.amount)}',
        color: transfer
            ? ink
            : income
            ? incomeColor
            : expenseColor,
      ),
    );
  }
}
