import 'package:flutter_test/flutter_test.dart';
import 'package:iqly_mobile/core/phone.dart';

void main() {
  test('a pasted number keeps its national digits, however it is written', () {
    for (final number in [
      '+234 803 555 4410',
      '2348035554410',
      '0803 555 4410',
      '803 555 4410',
    ]) {
      expect(ngDigitsOf(number), '8035554410', reason: number);
    }
  });
}
