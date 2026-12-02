import 'package:benim_masalim/utils/turkish_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sayılara doğru ayrılma eki gelir (okunuştaki son kelimeye göre)', () {
    const cases = {
      0: "0'dan", 1: "1'den", 2: "2'den", 3: "3'ten", 4: "4'ten", 5: "5'ten", 6: "6'dan", 7: "7'den",
      8: "8'den", 9: "9'dan", 10: "10'dan", 20: "20'den", 30: "30'dan", 40: "40'tan", 50: "50'den",
      60: "60'tan", 70: "70'ten", 80: "80'den", 90: "90'dan", 13: "13'ten", 100: "100'den", 1000: "1000'den",
      2000000: "2000000'dan",
    };
    cases.forEach((n, expected) => expect(withAblative(n), expected, reason: '$n'));
  });
}
