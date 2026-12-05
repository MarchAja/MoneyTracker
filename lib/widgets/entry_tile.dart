import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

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
