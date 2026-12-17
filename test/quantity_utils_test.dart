import 'package:flutter_test/flutter_test.dart';
import 'package:m_sales/utils/quantity_utils.dart';

void main() {
  test('allows a quantity equal to stock despite floating-point summation', () {
    expect(exceedsAvailableQuantity(10.500, 10.499999999999998), isFalse);
  });

  test('rejects a quantity that materially exceeds stock', () {
    expect(exceedsAvailableQuantity(10.501, 10.500), isTrue);
  });

  test('rejects a small but real quantity excess', () {
    expect(exceedsAvailableQuantity(10.5000000001, 10.500), isTrue);
  });

  test('does not treat a small real shortage as floating-point noise', () {
    expect(exceedsAvailableQuantity(10.500, 10.499), isTrue);
  });
}
