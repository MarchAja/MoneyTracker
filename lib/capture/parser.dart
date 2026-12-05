/// Generic reader for Indonesian bank and e-wallet notifications.
// shortcut: one keyword list for every app, not tested on real messages; add
// per-app rules once real texts that parse wrongly are known.
library;

final _amount = RegExp(
  r'(?:\bRp\.?|\bIDR)\s*(\d[\d.,]*)',
  caseSensitive: false,
);
final _notATransaction = RegExp(
  r'promo|voucher|diskon|menangkan|hingga rp|s\.?d\.? rp|\botp\b|kode verifikasi|gagal|ditolak|dibatalkan',
  caseSensitive: false,
);
final _income = RegExp(
  r'terima|nerima|dana masuk|uang masuk|masuk ke|refund|pengembalian',
  caseSensitive: false,
);
final _expense = RegExp(
  r'bayar|transfer\b.*\bke(pada)?\b|kirim|tarik|pembelian|debit|uang keluar|dana keluar|qris',
  caseSensitive: false,
);
final _topUp = RegExp(r'top ?up|isi saldo', caseSensitive: false);

/// Null when the message is not a transaction. `type` is null when unsure.
/// A top up is money moving between the user's own accounts, so its type is
/// left for the user to decide.
({int amount, String? type})? parseNotification(String title, String text) {
  final all = '$title $text'.replaceAll('\n', ' ');
  if (_notATransaction.hasMatch(all)) return null;
  // the first amount that is not a balance
  final match = _amount
      .allMatches(all)
      .where(
        (m) => !RegExp(
          // "saldo senilai Rp" is the money moved, not a balance
          r'saldo\W*((?!senilai|sebesar)\w+\W+){0,2}$',
          caseSensitive: false,
        ).hasMatch(all.substring(0, m.start)),
      )
      .firstOrNull;
  if (match == null) return null;
  final digits = match
      .group(1)!
      .replaceFirst(RegExp(r'[.,]$'), '') // sentence punctuation
      .replaceFirst(RegExp(r'[.,]\d{1,2}$'), '') // cents
      .replaceAll(RegExp(r'[.,]'), '');
  final amount = int.tryParse(digits);
  if (amount == null || amount < 1 || amount > 999999999999) return null;

  final income = _income.hasMatch(all);
  final expense = _expense.hasMatch(all);
  final type = _topUp.hasMatch(all) || income == expense
      ? null
      : income
      ? 'income'
      : 'expense';
  return (amount: amount, type: type);
}
