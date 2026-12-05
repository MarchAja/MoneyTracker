import 'package:intl/intl.dart';

final _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

/// Display only: 1250000 -> "Rp1.250.000". Storage and exports keep the plain int.
String formatRupiah(int amount) =>
    '${amount < 0 ? '−' : ''}${_rupiah.format(amount.abs())}';
