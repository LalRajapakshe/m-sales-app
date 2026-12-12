import 'package:flutter_test/flutter_test.dart';
import 'package:m_sales/models/gin_response.dart';

void main() {
  test('preserves fractional GIN quantity in the database row data', () {
    final lineItem = LineItems.fromJson({'ginStuQuantity': 12.75});

    expect(lineItem.ginStuQuantity, 12.75);
    expect(lineItem.toJson()['ginStuQuantity'], 12.75);
  });
}
