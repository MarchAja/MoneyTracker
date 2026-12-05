import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/util/rupiah.dart';

void main() {
  test('formats whole Rupiah', () {
    expect(formatRupiah(0), 'Rp0');
    expect(formatRupiah(25000), 'Rp25.000');
    expect(formatRupiah(999999999999), 'Rp999.999.999.999');
    expect(formatRupiah(-28000), '−Rp28.000');
  });
}
